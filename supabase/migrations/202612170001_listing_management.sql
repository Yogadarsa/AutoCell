begin;

-- Keep withdrawn listings for their message history and auction audit trail.
alter table public.market_listings add column deleted_at timestamptz;
drop policy browse on public.market_listings;
create policy browse on public.market_listings for select
  using (deleted_at is null or owner_id = auth.uid());
drop policy manage on public.market_listings;
create policy manage on public.market_listings for update to authenticated
  using (owner_id = auth.uid() and not auction and not sold and deleted_at is null)
  with check (owner_id = auth.uid() and not auction and deleted_at is null);

-- A retry of the same draft returns the existing listing.
create or replace function public.publish_vehicle(p_id uuid,p_details jsonb,p_price numeric,p_days int,p_increment numeric,p_reserve numeric)
returns void language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); vid text:='u_'||p_id;
begin
 if uid is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Sign in required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(vid,0));
 if exists(select from public.market_listings where id=vid and owner_id=uid and deleted_at is null) then return; end if;
 if nullif(trim(p_details->>'brand'),'') is null or nullif(trim(p_details->>'model'),'') is null or jsonb_typeof(p_details->'images') is distinct from 'array' or length(p_details::text)>30000 or coalesce(p_days,-1) not between 0 and 90 or p_price<>round(p_price,2) then raise exception 'Invalid listing'; end if;
 if exists(select from jsonb_array_elements_text(p_details->'images') x where x is null or x !~ ('^'||uid||'/'||p_id||'/[0-9]+$')) then raise exception 'Invalid photo'; end if;
 insert into public.market_listings(id,owner_id,details,price,auction) values(vid,uid,p_details,p_price,p_days>0);
 if p_days>0 then
 insert into public.auctions(vehicle_id,seller_id,current_bid,minimum_increment,reserve_met,ends_at) values(vid,uid,p_price,p_increment,p_reserve is null or p_price>=p_reserve,clock_timestamp()+make_interval(days=>p_days));
 insert into autocell_private.auction_reserves values(vid,p_reserve);
 end if;
end $$;

-- Retry photo uploads only while the draft is unpublished.
create policy read_own_vehicle_photos on storage.objects for select to authenticated
 using (bucket_id='auto-photos' and (storage.foldername(name))[1]=auth.uid()::text);
create policy retry_vehicle_photo on storage.objects for update to authenticated
 using (bucket_id='auto-photos' and (storage.foldername(name))[1]=auth.uid()::text
   and not exists(select from public.market_listings where id='u_'||(storage.foldername(name))[2]))
 with check (bucket_id='auto-photos' and (storage.foldername(name))[1]=auth.uid()::text
   and not exists(select from public.market_listings where id='u_'||(storage.foldername(name))[2]));

create function public.withdraw_vehicle(p_id text) returns void
language plpgsql security definer set search_path='' as $$
declare l public.market_listings; a public.auctions;
begin
 if auth.uid() is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Sign in required'; end if;
 select * into l from public.market_listings where id=p_id and owner_id=auth.uid() for update;
 if not found then raise exception 'Listing unavailable'; end if;
 if l.deleted_at is not null then return; end if;
 if l.auction then
 select * into a from public.auctions where vehicle_id=p_id for update;
 if not found or a.bid_count>0 then raise exception 'Auctions with bids cannot be deleted'; end if;
 update public.auctions set status='closed',updated_at=clock_timestamp() where vehicle_id=p_id;
 end if;
 update public.market_listings set deleted_at=clock_timestamp() where id=p_id;
end $$;
revoke all on function public.withdraw_vehicle(text) from public,anon;
grant execute on function public.withdraw_vehicle(text) to authenticated;
commit;
