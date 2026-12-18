-- Run against a disposable database after all marketplace migrations.
begin;
insert into auth.users(id) values
 ('11111111-1111-4111-8111-111111111111'),
 ('22222222-2222-4222-8222-222222222222');
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.publish_vehicle('33333333-3333-4333-8333-333333333333','{"images":[],"brand":"Test","model":"X"}',100,0,10,null);
select public.publish_vehicle('33333333-3333-4333-8333-333333333333','{"images":[],"brand":"Test","model":"X"}',100,0,10,null);
do $$ begin
 if (select count(*) from public.market_listings where id='u_33333333-3333-4333-8333-333333333333')<>1 then raise exception 'Duplicate draft'; end if;
end $$;
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
do $$ begin
 begin
  perform public.withdraw_vehicle('u_33333333-3333-4333-8333-333333333333');
  raise exception 'Unauthorized withdrawal succeeded' using errcode='P0002';
 exception when raise_exception then
  if sqlerrm<>'Listing unavailable' then raise; end if;
 end;
end $$;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.withdraw_vehicle('u_33333333-3333-4333-8333-333333333333');
select public.publish_vehicle('44444444-4444-4444-8444-444444444444','{"images":[],"brand":"Test","model":"Auction"}',100,2,10,null);
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
select public.place_bid('u_44444444-4444-4444-8444-444444444444',110,gen_random_uuid());
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 begin
  perform public.withdraw_vehicle('u_44444444-4444-4444-8444-444444444444');
  raise exception 'Withdrawal with bids succeeded' using errcode='P0002';
 exception when raise_exception then
  if sqlerrm<>'Auctions with bids cannot be deleted' then raise; end if;
 end;
end $$;
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
do $$ begin
 if exists(select from public.market_listings where id='u_33333333-3333-4333-8333-333333333333') then raise exception 'Withdrawn listing visible'; end if;
end $$;
rollback;
