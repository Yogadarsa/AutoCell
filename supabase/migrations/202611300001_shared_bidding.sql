-- Run as the database owner (Supabase SQL Editor or `supabase db push`).
-- Auction creation/configuration is an administrator operation. Clients may
-- read auctions and submit bids only through place_bid().
begin;

create schema if not exists autocell_private;
revoke all on schema autocell_private from public, anon, authenticated;

create table public.auctions (
  vehicle_id text primary key,
  seller_id uuid references auth.users(id),
  current_bid numeric(14, 2) not null check (current_bid between 0 and 999999999999.99),
  bid_count integer not null default 0 check (bid_count >= 0),
  reserve_met boolean not null default false,
  ends_at timestamptz not null,
  minimum_increment numeric(14, 2) not null check (minimum_increment between 0.01 and 999999999999.99),
  status text not null default 'open' check (status in ('open', 'closed')),
  highest_bidder_id uuid references auth.users(id),
  winner_id uuid references auth.users(id),
  bid_history jsonb not null default '[]'::jsonb
    check (jsonb_typeof(bid_history) = 'array' and jsonb_array_length(bid_history) <= 50),
  created_at timestamptz not null default clock_timestamp(),
  updated_at timestamptz not null default clock_timestamp(),
  check (winner_id is null or status = 'closed')
);

-- The reserve amount is never returned by the public auction feed.
create table autocell_private.auction_reserves (
  vehicle_id text primary key references public.auctions(vehicle_id) on delete cascade,
  reserve_price numeric(14, 2) check (reserve_price between 0 and 999999999999.99)
);
revoke all on autocell_private.auction_reserves from public, anon, authenticated;

-- Every accepted bid is retained here; the public feed contains a preview only.
-- The client-generated UUID is also the idempotency key for retries.
create table public.bids (
  id uuid primary key,
  vehicle_id text not null references public.auctions(vehicle_id),
  user_id uuid not null references auth.users(id),
  amount numeric(14, 2) not null check (amount between 0.01 and 999999999999.99),
  created_at timestamptz not null default clock_timestamp()
);
create index bids_auction_history_idx on public.bids(vehicle_id, created_at desc, id);
create index bids_user_history_idx on public.bids(user_id, created_at desc);
create index auctions_due_idx on public.auctions(ends_at) where status = 'open';

-- One durable membership per bidder/auction keeps "My Bids" correct even when
-- that bidder's last bid is older than the public 50-bid preview.
create table public.auction_participants (
  vehicle_id text not null references public.auctions(vehicle_id),
  user_id uuid not null references auth.users(id),
  primary key (vehicle_id, user_id)
);
create index auction_participants_user_idx on public.auction_participants(user_id);

alter table public.auctions enable row level security;
alter table public.bids enable row level security;
alter table public.auction_participants enable row level security;

revoke all on public.auctions, public.bids, public.auction_participants from public, anon, authenticated;
grant select on public.auctions to anon, authenticated;
grant select on public.bids, public.auction_participants to authenticated;

create policy auctions_read on public.auctions for select to anon, authenticated using (true);
create policy own_bids_read on public.bids for select to authenticated
  using ((select auth.uid()) = user_id);
create policy own_participation_read on public.auction_participants for select to authenticated
  using ((select auth.uid()) = user_id);

create function public.place_bid(p_vehicle_id text, p_amount numeric, p_request_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_auction public.auctions%rowtype;
  v_existing public.bids%rowtype;
  v_reserve numeric;
  v_now timestamptz;
  v_entry jsonb;
  v_history jsonb;
begin
  if v_user_id is null then
    raise exception 'Sign in to place a bid.' using errcode = '42501';
  end if;
  -- Supabase anonymous sessions also have the authenticated database role.
  -- Require a registered account even if anonymous sign-ins are later enabled.
  if coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    raise exception 'Create an account and sign in to place a bid.' using errcode = '42501';
  end if;
  if p_request_id is null then
    raise exception 'A bid request ID is required.';
  end if;
  if p_amount is null
     or p_amount::text in ('NaN', 'Infinity', '-Infinity')
     or p_amount <= 0
     or p_amount > 999999999999.99
     or p_amount <> round(p_amount, 2) then
    raise exception 'Enter a valid positive bid with at most two decimal places.';
  end if;

  -- The request lock also serializes accidental reuse across different auctions.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_request_id::text, 0));
  select * into v_auction from public.auctions
    where vehicle_id = p_vehicle_id for update;
  if not found then
    raise exception 'This auction is not available for online bidding.';
  end if;

  select * into v_existing from public.bids where id = p_request_id;
  if found then
    if v_existing.user_id <> v_user_id or v_existing.vehicle_id <> p_vehicle_id
       or v_existing.amount <> p_amount then
      raise exception 'This bid request ID was already used for a different bid.';
    end if;
    -- A successful request may safely be retried after outbidding or closure.
    return to_jsonb(v_auction);
  end if;

  -- Read wall-clock time after acquiring the lock. A request waiting behind
  -- another bid cannot use its earlier transaction-start time to bid late.
  v_now := clock_timestamp();
  if v_auction.status <> 'open' or v_auction.ends_at <= v_now then
    raise exception 'This auction has ended.';
  end if;
  if v_auction.seller_id = v_user_id then
    raise exception 'You cannot bid on your own auction.';
  end if;
  if p_amount < v_auction.current_bid + v_auction.minimum_increment then
    raise exception 'Minimum bid must be at least €%.',
      to_char(v_auction.current_bid + v_auction.minimum_increment, 'FM999999999999990.00');
  end if;

  select reserve_price into v_reserve from autocell_private.auction_reserves
    where vehicle_id = p_vehicle_id;
  insert into public.bids(id, vehicle_id, user_id, amount, created_at)
    values (p_request_id, p_vehicle_id, v_user_id, p_amount, v_now);
  insert into public.auction_participants(vehicle_id, user_id)
    values (p_vehicle_id, v_user_id) on conflict do nothing;
  v_entry := jsonb_build_object('id', p_request_id, 'user_id', v_user_id,
    'amount', p_amount, 'created_at', v_now);
  select jsonb_agg(entry order by position) into v_history
    from jsonb_array_elements(jsonb_build_array(v_entry) || v_auction.bid_history)
      with ordinality as preview(entry, position) where position <= 50;

  update public.auctions set
    current_bid = p_amount,
    bid_count = bid_count + 1,
    highest_bidder_id = v_user_id,
    reserve_met = v_reserve is null or p_amount >= v_reserve,
    bid_history = v_history,
    updated_at = v_now
    where vehicle_id = p_vehicle_id returning * into v_auction;
  return to_jsonb(v_auction);
end;
$$;
revoke all on function public.place_bid(text, numeric, uuid) from public, anon;
grant execute on function public.place_bid(text, numeric, uuid) to authenticated;

-- Only the database owner / scheduled worker can settle auctions. Bidders
-- cannot declare themselves a winner or reset deadlines. SKIP LOCKED avoids
-- waiting behind a currently committing bid; a later run handles that row.
create function public.settle_expired_auctions()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  with due as (
    select vehicle_id from public.auctions
    where status = 'open' and ends_at <= clock_timestamp()
    order by vehicle_id for update skip locked
  ), settled as (
    update public.auctions as auction set
      status = 'closed',
      winner_id = case when auction.reserve_met and auction.bid_count > 0
        then auction.highest_bidder_id else null end,
      updated_at = clock_timestamp()
    where auction.vehicle_id in (select vehicle_id from due) returning 1
  ) select count(*)::integer into v_count from settled;
  return v_count;
end;
$$;
revoke all on function public.settle_expired_auctions() from public, anon, authenticated;
grant execute on function public.settle_expired_auctions() to service_role;

-- Publish only the auction feed and each user's own participation records.
-- Supabase's Realtime service applies the SELECT policies above.
do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
  if not exists (select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'auctions') then
    alter publication supabase_realtime add table public.auctions;
  end if;
  if not exists (select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'auction_participants') then
    alter publication supabase_realtime add table public.auction_participants;
  end if;
end;
$$;

commit;
