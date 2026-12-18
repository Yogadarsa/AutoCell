begin;
insert into auth.users(id) values ('11111111-1111-4111-8111-111111111111'),('22222222-2222-4222-8222-222222222222');
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.publish_vehicle('33333333-3333-4333-8333-333333333333','{"images":[],"brand":"Test","model":"X"}',100,2,10,120);
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
select public.place_bid('u_33333333-3333-4333-8333-333333333333',120,gen_random_uuid());
insert into public.market_messages(listing,recipient,body) values ('u_33333333-3333-4333-8333-333333333333','11111111-1111-4111-8111-111111111111','Test drive?');
insert into public.market_saved(vehicle_id) values ('v6');
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 if exists(select from public.market_saved) or not exists(select from public.market_messages where body='Test drive?') then raise exception 'account isolation failed'; end if;
end $$;
rollback;
