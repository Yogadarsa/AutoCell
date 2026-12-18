begin;
create table public.market_listings(
 id text primary key, owner_id uuid not null references auth.users,
 details jsonb not null, price numeric(14,2) not null check(price>0 and price<1000000000000),
 auction boolean not null, sold boolean not null default false, created_at timestamptz default now());
create table public.market_saved(
 user_id uuid default auth.uid() references auth.users, vehicle_id text, primary key(user_id,vehicle_id));
create table public.market_messages(
 id uuid primary key default gen_random_uuid(), listing text not null references public.market_listings,
 sender uuid not null default auth.uid() references auth.users, recipient uuid not null references auth.users,
 body text not null check(length(trim(body)) between 1 and 1500), created_at timestamptz not null default clock_timestamp(),
 check(sender<>recipient));
create index market_inbox on public.market_messages(recipient,created_at desc);
create index market_outbox on public.market_messages(sender,created_at desc);
alter table public.market_listings enable row level security;
alter table public.market_saved enable row level security;
alter table public.market_messages enable row level security;
revoke all on public.market_listings,public.market_saved,public.market_messages from public,anon,authenticated;
grant select on public.market_listings to anon,authenticated;
grant update(sold,price) on public.market_listings to authenticated;
grant select,insert,delete on public.market_saved to authenticated;
grant select,insert(listing,recipient,body) on public.market_messages to authenticated;
create policy browse on public.market_listings for select using(true);
create policy manage on public.market_listings for update to authenticated using(owner_id=auth.uid() and not auction and not sold) with check(owner_id=auth.uid() and not auction);
create policy saved on public.market_saved to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy read_chat on public.market_messages for select to authenticated using(auth.uid() in(sender,recipient));
create policy write_chat on public.market_messages for insert to authenticated with check(sender=auth.uid() and exists(select 1 from public.market_listings l where l.id=listing and l.owner_id in(sender,recipient)));
create function public.publish_vehicle(p_id uuid,p_details jsonb,p_price numeric,p_days int,p_increment numeric,p_reserve numeric)
returns void language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); vid text:='u_'||p_id;
begin
 if uid is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Sign in required'; end if;
 if nullif(trim(p_details->>'brand'),'') is null or nullif(trim(p_details->>'model'),'') is null or jsonb_typeof(p_details->'images') is distinct from 'array' or length(p_details::text)>30000 or coalesce(p_days,-1) not between 0 and 90 or p_price<>round(p_price,2) then raise exception 'Invalid listing'; end if;
 if exists(select from jsonb_array_elements_text(p_details->'images') x where x is null or x !~ ('^'||uid||'/'||p_id||'/[0-9]+$')) then raise exception 'Invalid photo'; end if;
 insert into public.market_listings(id,owner_id,details,price,auction) values(vid,uid,p_details,p_price,p_days>0);
 if p_days>0 then
 insert into public.auctions(vehicle_id,seller_id,current_bid,minimum_increment,reserve_met,ends_at) values(vid,uid,p_price,p_increment,p_reserve is null or p_price>=p_reserve,clock_timestamp()+make_interval(days=>p_days));
 insert into autocell_private.auction_reserves values(vid,p_reserve);
 end if;
end $$;
revoke all on function public.publish_vehicle(uuid,jsonb,numeric,int,numeric,numeric) from public,anon;
grant execute on function public.publish_vehicle(uuid,jsonb,numeric,int,numeric,numeric) to authenticated;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('auto-photos','auto-photos',true,5242880,array['image/jpeg','image/png','image/webp']);
create policy upload_vehicle on storage.objects for insert to authenticated with check(bucket_id='auto-photos' and (storage.foldername(name))[1]=auth.uid()::text);
alter publication supabase_realtime add table public.market_listings,public.market_saved,public.market_messages;
commit;
