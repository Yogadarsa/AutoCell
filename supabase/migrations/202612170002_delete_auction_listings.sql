begin;

-- Messages keep a reference to the original listing ID after an auction
-- is deleted. Reserving the ID also prevents stale drafts from restoring it.
lock table public.market_listings in share row exclusive mode;
create table autocell_private.market_listing_keys (
  id text primary key,
  owner_id uuid not null
);
alter table autocell_private.market_listing_keys enable row level security;
revoke all on autocell_private.market_listing_keys from public, anon, authenticated;

insert into autocell_private.market_listing_keys (id, owner_id)
select id, owner_id from public.market_listings;

create function autocell_private.record_market_listing_key() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into autocell_private.market_listing_keys (id, owner_id)
  values (new.id, new.owner_id);
  return new;
end;
$$;
revoke all on function autocell_private.record_market_listing_key()
  from public, anon, authenticated;

create trigger record_market_listing_key
after insert on public.market_listings
for each row execute function autocell_private.record_market_listing_key();

alter table public.market_messages
  drop constraint market_messages_listing_fkey,
  add constraint market_messages_listing_fkey
    foreign key (listing) references autocell_private.market_listing_keys(id);

create or replace function public.withdraw_vehicle(p_id text) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  seller_id uuid := auth.uid();
  listing public.market_listings%rowtype;
  auction public.auctions%rowtype;
begin
  if seller_id is null or coalesce((auth.jwt()->>'is_anonymous')::boolean, false) then
    raise exception 'Sign in required';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id, 0));
  select * into listing from public.market_listings
    where id = p_id and owner_id = seller_id for update;
  if not found then
    if exists (
      select 1 from autocell_private.market_listing_keys
      where id = p_id and owner_id = seller_id
    ) then
      return;
    end if;
    raise exception 'Listing unavailable';
  end if;

  if not listing.auction then
    if listing.deleted_at is null then
      update public.market_listings set deleted_at = clock_timestamp() where id = p_id;
    end if;
    return;
  end if;

  -- The bid function locks the same auction row before accepting a bid.
  select * into auction from public.auctions where vehicle_id = p_id for update;
  if found then
    if auction.seller_id is distinct from seller_id then
      raise exception 'Listing unavailable';
    end if;
    if auction.bid_count > 0 or auction.highest_bidder_id is not null
        or auction.winner_id is not null
        or exists (select 1 from public.bids where vehicle_id = p_id)
        or exists (select 1 from public.auction_participants where vehicle_id = p_id) then
      raise exception 'Auctions with bids cannot be deleted';
    end if;

    -- The reserve is deleted by its existing foreign-key cascade.
    delete from public.auctions where vehicle_id = p_id;
  end if;

  delete from public.market_saved where vehicle_id = p_id;
  delete from public.market_listings where id = p_id;
end;
$$;

commit;
