-- Run against a disposable database after all marketplace migrations.
begin;

insert into auth.users (id) values
  ('11111111-1111-4111-8111-111111111111'),
  ('22222222-2222-4222-8222-222222222222');

set local role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
select public.publish_vehicle(
  '33333333-3333-4333-8333-333333333333',
  '{"images":[],"brand":"Test","model":"Seller auction"}',
  100, 3, 10, 120
);

select set_config('request.jwt.claim.sub', '22222222-2222-4222-8222-222222222222', true);
insert into public.market_messages (listing, recipient, body) values (
  'u_33333333-3333-4333-8333-333333333333',
  '11111111-1111-4111-8111-111111111111',
  'Is the car available for a viewing?'
);
insert into public.market_saved (vehicle_id) values ('u_33333333-3333-4333-8333-333333333333');
do $$
begin
  begin
    perform public.withdraw_vehicle('u_33333333-3333-4333-8333-333333333333');
    raise exception 'Another user deleted the auction' using errcode = 'P0002';
  exception when raise_exception then
    if sqlerrm <> 'Listing unavailable' then raise; end if;
  end;
end;
$$;

select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
select public.withdraw_vehicle('u_33333333-3333-4333-8333-333333333333');
select public.withdraw_vehicle('u_33333333-3333-4333-8333-333333333333');

do $$
begin
  begin
    perform public.publish_vehicle(
      '33333333-3333-4333-8333-333333333333',
      '{"images":[],"brand":"Test","model":"Seller auction"}',
      100, 3, 10, 120
    );
    raise exception 'A stale draft recreated the deleted auction';
  exception when unique_violation then null;
  end;
end;
$$;

reset role;
do $$
declare
  deleted_id constant text := 'u_33333333-3333-4333-8333-333333333333';
begin
  if exists (select 1 from public.market_listings where id = deleted_id)
      or exists (select 1 from public.auctions where vehicle_id = deleted_id)
      or exists (select 1 from autocell_private.auction_reserves where vehicle_id = deleted_id)
      or exists (select 1 from public.market_saved where vehicle_id = deleted_id) then
    raise exception 'Auction data was retained instead of deleted';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub', '22222222-2222-4222-8222-222222222222', true);
do $$
begin
  if not exists (
    select 1 from public.market_messages
    where listing = 'u_33333333-3333-4333-8333-333333333333'
  ) then
    raise exception 'Buyer lost the existing message';
  end if;
end;
$$;

-- An earlier withdrawal may have left a hidden listing without an auction.
select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
select public.publish_vehicle(
  '55555555-5555-4555-8555-555555555555',
  '{"images":[],"brand":"Test","model":"Old withdrawal"}',
  100, 3, 10, 120
);
reset role;
update public.market_listings set deleted_at = clock_timestamp()
  where id = 'u_55555555-5555-4555-8555-555555555555';
delete from public.auctions where vehicle_id = 'u_55555555-5555-4555-8555-555555555555';
set local role authenticated;
select public.withdraw_vehicle('u_55555555-5555-4555-8555-555555555555');
reset role;
do $$
begin
  if exists (select 1 from public.market_listings where id = 'u_55555555-5555-4555-8555-555555555555') then
    raise exception 'Previously withdrawn listing was retained';
  end if;
end;
$$;
rollback;
