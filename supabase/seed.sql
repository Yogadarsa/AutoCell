-- Optional demo catalog auction setup. Run once as the database owner.
-- Opening amounts match lib/core/mock/mock_data.dart, but fabricated bid
-- counts/history are deliberately not imported. No real bidder exists yet.
-- Re-running this script never resets bids, deadlines, winners, or reserves.
begin;
with examples(vehicle_id, opening_bid, increment, reserve_price, duration) as (
  values
    ('v6', 14800::numeric, 100::numeric, 13500::numeric, interval '1 hour 32 minutes'),
    ('v7', 17600, 100, 16000, interval '4 hours 15 minutes'),
    ('v16', 11200, 100, 12000, interval '6 hours 45 minutes'),
    ('v18', 19200, 200, 18000, interval '45 minutes'),
    ('v22', 36500, 500, 35000, interval '12 hours 20 minutes')
), inserted as (
  insert into public.auctions(vehicle_id, current_bid, minimum_increment, reserve_met, ends_at)
  select vehicle_id, opening_bid, increment, opening_bid >= reserve_price,
    clock_timestamp() + duration from examples
  on conflict (vehicle_id) do nothing returning vehicle_id
)
insert into autocell_private.auction_reserves(vehicle_id, reserve_price)
  select examples.vehicle_id, examples.reserve_price from examples
  join inserted using (vehicle_id);
commit;
