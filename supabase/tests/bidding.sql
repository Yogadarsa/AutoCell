-- Run as database owner after the migration, in a test database.
-- All fixture users, auctions and accepted bids are rolled back at the end.
begin;

create function pg_temp.assert_true(condition boolean, description text)
returns void language plpgsql as $$
begin
  if condition is distinct from true then
    raise exception 'Assertion failed: %', description;
  end if;
end;
$$;

create function pg_temp.expect_error(command text, expected_state text, message_fragment text default null)
returns void language plpgsql as $$
declare
  caught boolean := false;
begin
  begin
    execute command;
  exception when others then
    if sqlstate <> expected_state then
      raise exception 'Expected SQLSTATE %, got %: %', expected_state, sqlstate, sqlerrm;
    end if;
    if message_fragment is not null and position(message_fragment in sqlerrm) = 0 then
      raise exception 'Expected message containing %, got %', message_fragment, sqlerrm;
    end if;
    caught := true;
  end;
  if not caught then
    raise exception 'Expected rejection, but command succeeded: %', command;
  end if;
end;
$$;

insert into auth.users(id, email) values
  ('00000000-0000-4000-8000-000000000001', 'autocell-bidder-a@example.invalid'),
  ('00000000-0000-4000-8000-000000000002', 'autocell-bidder-b@example.invalid'),
  ('00000000-0000-4000-8000-000000000003', 'autocell-seller@example.invalid');

insert into public.auctions(vehicle_id, seller_id, current_bid, minimum_increment, ends_at) values
  ('__test_bid', '00000000-0000-4000-8000-000000000003', 100, 10, clock_timestamp() + interval '1 hour'),
  ('__test_reserve', null, 100, 10, clock_timestamp() + interval '1 hour'),
  ('__test_no_bids', null, 100, 10, clock_timestamp() - interval '1 second'),
  ('__test_history', null, 100, 10, clock_timestamp() + interval '1 hour');
insert into autocell_private.auction_reserves(vehicle_id, reserve_price) values
  ('__test_bid', 120), ('__test_reserve', 200);

set local role anon;
select pg_temp.assert_true((select count(*) = 1 from public.auctions where vehicle_id = '__test_bid'), 'Guests can browse auctions');
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 110, '10000000-0000-4000-8000-000000000001')$cmd$, '42501');
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub', '', true);
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 110, '10000000-0000-4000-8000-000000000001')$cmd$, '42501', 'Sign in');
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000001', true);
select set_config('request.jwt.claims', '{"is_anonymous":true}', true);
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 110, '10000000-0000-4000-8000-000000000001')$cmd$, '42501', 'Create an account');
select set_config('request.jwt.claims', '{"is_anonymous":false}', true);

-- Permissions are checked under the actual unprivileged application role.
select pg_temp.expect_error($cmd$update public.auctions set current_bid = 1 where vehicle_id = '__test_bid'$cmd$, '42501');
select pg_temp.expect_error($cmd$insert into public.bids(id, vehicle_id, user_id, amount) values ('10000000-0000-4000-8000-000000000099', '__test_bid', '00000000-0000-4000-8000-000000000001', 1)$cmd$, '42501');
select pg_temp.expect_error($cmd$insert into public.auction_participants(vehicle_id, user_id) values ('__test_bid', '00000000-0000-4000-8000-000000000001')$cmd$, '42501');
select pg_temp.expect_error($cmd$select reserve_price from autocell_private.auction_reserves$cmd$, '42501');
select pg_temp.expect_error($cmd$select public.settle_expired_auctions()$cmd$, '42501');

select pg_temp.assert_true((public.place_bid('__test_bid', 110, '10000000-0000-4000-8000-000000000001')->>'bid_count')::integer = 1, 'First valid bid accepted');
select pg_temp.assert_true((select not reserve_met and highest_bidder_id = auth.uid() from public.auctions where vehicle_id = '__test_bid'), 'Server stores authenticated highest bidder and unmet reserve');
select public.place_bid('__test_bid', 110, '10000000-0000-4000-8000-000000000001');
select pg_temp.assert_true((select bid_count = 1 from public.auctions where vehicle_id = '__test_bid'), 'Retry accepted once');
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 120, '10000000-0000-4000-8000-000000000001')$cmd$, 'P0001', 'already used');
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 110, '10000000-0000-4000-8000-000000000003')$cmd$, 'P0001', 'Minimum bid');
select pg_temp.expect_error($cmd$select public.place_bid('__missing_auction', 110, '10000000-0000-4000-8000-000000000003')$cmd$, 'P0001', 'not available');
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', null, '10000000-0000-4000-8000-000000000003')$cmd$, 'P0001', 'valid positive bid');
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 120, null)$cmd$, 'P0001', 'request ID');

do $$
declare amount numeric;
begin
  foreach amount in array array['NaN'::numeric, 'Infinity'::numeric, '-Infinity'::numeric, 0, -1, 120.001, 1000000000000] loop
    perform pg_temp.expect_error(format('select public.place_bid(%L, %L::numeric, %L::uuid)',
      '__test_bid', amount, '10000000-0000-4000-8000-000000000003'), 'P0001', 'valid positive bid');
  end loop;
end;
$$;

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000003', true);
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 120, '10000000-0000-4000-8000-000000000003')$cmd$, 'P0001', 'own auction');

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000002', true);
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 110, '10000000-0000-4000-8000-000000000001')$cmd$, 'P0001', 'already used');
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 110, '10000000-0000-4000-8000-000000000002')$cmd$, 'P0001', 'Minimum bid');
select public.place_bid('__test_bid', 120, '10000000-0000-4000-8000-000000000002');
select pg_temp.assert_true((select bid_count = 2 and reserve_met and highest_bidder_id = auth.uid() from public.auctions where vehicle_id = '__test_bid'), 'Second bid replaces highest and meets reserve');
select pg_temp.assert_true((select count(*) = 1 from public.bids where vehicle_id = '__test_bid'), 'RLS hides other bidders full history');
select pg_temp.assert_true((select count(*) = 1 from public.auction_participants where vehicle_id = '__test_bid'), 'RLS hides other participants');
select pg_temp.expect_error($cmd$select public.place_bid('__test_reserve', 120, '10000000-0000-4000-8000-000000000002')$cmd$, 'P0001', 'already used');

-- Full history persists beyond the public preview and membership remains.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000001', true);
do $$
declare i integer;
begin
  for i in 1..55 loop
    perform public.place_bid('__test_history', 100 + 10 * i, gen_random_uuid());
  end loop;
end;
$$;
select pg_temp.assert_true((select count(*) = 55 from public.bids where vehicle_id = '__test_history'), 'All accepted bids persist');
select pg_temp.assert_true((select bid_count = 55 and jsonb_array_length(bid_history) = 50 from public.auctions where vehicle_id = '__test_history'), 'Public preview bounded to latest 50');
select pg_temp.assert_true((select count(*) = 1 from public.auction_participants where vehicle_id = '__test_history'), 'Repeated bids create one participation record');
select public.place_bid('__test_reserve', 110, '10000000-0000-4000-8000-000000000004');
reset role;

update public.auctions set ends_at = clock_timestamp() - interval '1 second'
  where vehicle_id in ('__test_bid', '__test_reserve');
set local role authenticated;
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 130, '10000000-0000-4000-8000-000000000005')$cmd$, 'P0001', 'ended');
reset role;
select public.settle_expired_auctions();
select pg_temp.assert_true((select status = 'closed' and winner_id = '00000000-0000-4000-8000-000000000002'::uuid from public.auctions where vehicle_id = '__test_bid'), 'Reserve-met highest bidder wins');
select pg_temp.assert_true((select status = 'closed' and winner_id is null from public.auctions where vehicle_id = '__test_reserve'), 'Reserve-not-met auction has no winner');
select pg_temp.assert_true((select status = 'closed' and winner_id is null from public.auctions where vehicle_id = '__test_no_bids'), 'No-bid auction has no winner');
select pg_temp.assert_true(public.settle_expired_auctions() = 0, 'Settlement is idempotent');

set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000002', true);
select public.place_bid('__test_bid', 120, '10000000-0000-4000-8000-000000000002');
select pg_temp.assert_true((select bid_count = 2 from public.auctions where vehicle_id = '__test_bid'), 'Closed-auction retry does not create another bid');
select pg_temp.expect_error($cmd$select public.place_bid('__test_bid', 130, '10000000-0000-4000-8000-000000000005')$cmd$, 'P0001', 'ended');
reset role;

rollback;
