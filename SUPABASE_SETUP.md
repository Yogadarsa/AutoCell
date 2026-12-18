# Auto Cell: Supabase bidding setup

Supabase stores authenticated bids, auction deadlines, minimum increments,
participants and winners. The online catalog displays marketplace listings from
Supabase. The original sample catalog is available in the offline demo.

## Create the database

1. Create a project in the [Supabase dashboard](https://supabase.com/dashboard).
2. In **SQL Editor**, run
   [`supabase/migrations/202611300001_shared_bidding.sql`](supabase/migrations/202611300001_shared_bidding.sql)
   once. It creates tables, permissions, row-level security, the atomic bidding
   function, and Realtime publication entries.
3. Skip the legacy [`supabase/seed.sql`](supabase/seed.sql) for the current app.
   It creates auctions for the old sample catalog. Create online listings
   through the app's Sell screen after applying the marketplace migration.
4. Enable `pg_cron` in **Database → Extensions**, then run
   [`supabase/schedule_auction_close.sql`](supabase/schedule_auction_close.sql).
   It closes expired auctions and records winners once per minute, even when
   nobody has the app open. Re-running the scheduling script updates the same job.
5. After the shared bidding migration, run [the marketplace migration](supabase/migrations/202612160001_market.sql)
   once in SQL Editor. Existing bidding projects can skip directly to this step.
   Listing photos are public. Use JPEG, PNG or WebP up to 5 MB per file.
6. Run [listing management](supabase/migrations/202612170001_listing_management.sql)
   once after the marketplace migration. It enables safe draft retries and
   seller withdrawal.
7. Run [auction deletion](supabase/migrations/202612170002_delete_auction_listings.sql)
   once after listing management. When a seller deletes an auction with no bids,
   Supabase removes its listing, auction, reserve and saved references. Message
   history stays available. Uploaded files are managed separately in Storage.
   Fixed-price listings use withdrawal. Sellers can find earlier auction
   withdrawals under **My listings → Previously removed auctions**.
8. With two separate accounts, publish a vehicle with a photo, save it from the
   second account, message the seller and verify the reply. Agree on payment
   and pickup directly. For fixed prices the seller can mark the vehicle sold.
   Test auction settlement separately with a second listing.

The connected project has five fixed-price test listings and three seven-day
test auctions under Dhanish. These records are stored in Supabase. Auction
deadlines and results persist across app restarts.

For an administrator-created auction, insert a `public.auctions` row and its
optional reserve into `autocell_private.auction_reserves` in one transaction.
Its `vehicle_id` must match the marketplace listing ID. Set its authenticated
`seller_id` to prevent the seller from bidding on their own auction.

## Configure accounts

Enable **Email** in **Authentication → Sign In / Providers** and keep anonymous
sign-ins disabled. Login and registration use email/password accounts.

With email confirmation enabled, users must confirm their email before signing
in. Configure a working email provider for public use; Supabase's built-in email
service is limited and intended for testing. Google sign-in is not required.

For the local web demo, set **Authentication → URL Configuration → Site URL**
to `http://localhost:3000`. Run Flutter with the fixed web port shown below and
leave it running while opening confirmation emails. When you deploy the web
app, update Site URL to its public HTTPS address and configure any additional
approved redirects there. Open local confirmation links on the development
computer, then return to the app to sign in.

Use two distinct confirmed accounts to test two bidders. Tabs in the same browser
profile normally share a session; use a private window or another device for
the second account.

## Run the app

Copy the **Project URL** and **publishable key** from your project's **Connect**
dialog or API settings. A legacy `anon` key also works. These credentials are
intended for client apps. Never put a secret/service-role key or database
password in Dart or build flags.

Run from PowerShell in the project folder:

```powershell
flutter pub get
flutter run -d chrome --web-port=3000 --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_KEY
```

Build Android with the same configuration:

```powershell
flutter build apk --release --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_KEY
```

Use the same URL and public key on every device. When both values are absent,
the app runs a local demonstration: bids are not shared or permanent. When
Supabase is configured, backend failures are shown instead of silently saving
an online bid locally.

`SUPABASE_PUBLISHABLE_KEY` is also supported and takes precedence over
`SUPABASE_ANON_KEY` when both are supplied. The examples above use the latter
flag so they also work with legacy anon keys.

## Verify it

For messaging, open a listing as the buyer and tap **Contact Seller**.
The seller can reply from **Profile → Messages & pickup** or the listing's
**Messages** button. Test auction deletion using **My listings → Delete** on
an auction with no bids. Check that the vehicle ID is gone from both
`market_listings` and `auctions` in the Table Editor.

1. Sign in as account A and bid on an auction.
2. On another device or private window, sign in as account B. The amount, bid
   count and recent history should update on both devices.
3. Submit the same minimum amount from both accounts simultaneously. One should
   succeed; the other should receive the new minimum.
4. Check **My Bids**. Each account should see auctions it actually participated
   in, including bids older than the recent-history preview.
5. In a dedicated test auction, move `ends_at` just ahead with the SQL Editor.
   After that time, new bids must fail. Within the next scheduled minute,
   `status` becomes `closed`. A winner is recorded only if at least one real
   bid was accepted and the reserve was met.
6. Restart the app and verify bids, deadlines and outcomes persist.

The database owner can run `select public.settle_expired_auctions();` to settle
immediately while testing. Client accounts cannot call this function.

## Database contract

| Object | Purpose | Client access |
| --- | --- | --- |
| `public.auctions` | Amount, deadline, increment, status, highest bidder, winner, recent 50 bids | Public read only |
| `public.bids` | Complete accepted bid history and retry IDs | Read own bids |
| `public.auction_participants` | Durable My Bids membership | Read own records |
| `autocell_private.auction_reserves` | Hidden reserve amounts | No access |
| `place_bid(p_vehicle_id, p_amount, p_request_id)` | Atomic bid submission | Authenticated execute |
| `settle_expired_auctions()` | Finalize expired auctions | Owner/scheduled worker only |

`place_bid` returns the updated auction row as JSON, or raises a validation
error. It locks the auction row, then checks the database wall clock and minimum
amount. The verified Auth session supplies identity; anonymous sessions cannot
bid even if the project enables them later. Clients cannot override
reserves, increments, deadlines, bid counts or winners. All bid changes commit
in one transaction. Reusing an accepted request UUID with the same account,
auction and amount returns the current state without adding another bid, even
after the auction has closed. Reusing it for a different bid is rejected.

Recent public history includes bidder UUIDs and amounts, never emails or
passwords. Complete histories are retained independently of the 50-bid preview.

## Database tests

Run [`supabase/tests/bidding.sql`](supabase/tests/bidding.sql) as database owner
against a separate test project after applying the migration. It creates
temporary fixtures and rolls all changes back. It verifies role permissions,
account isolation, bid amounts, minimum increments, retries, seller self-bids,
expiry, reserves, winners, and full-history retention.

For an **empty disposable PostgreSQL database only**, run
[`supabase/tests/bootstrap.sql`](supabase/tests/bootstrap.sql) first to emulate
Supabase's Auth roles. Never run the bootstrap in a hosted Supabase project.
Core tests do not require the optional `pg_cron` extension.

These database tests emulate the identity supplied by Supabase's API; they do
not validate JWT signatures or exercise cloud Realtime, scheduled Cron runs, or
simultaneous database connections. Verify those with the two-device steps above
after connecting a real project.

```powershell
psql $env:AUTO_CELL_TEST_DATABASE_URL -v ON_ERROR_STOP=1 -f supabase/tests/bootstrap.sql
psql $env:AUTO_CELL_TEST_DATABASE_URL -v ON_ERROR_STOP=1 -f supabase/migrations/202611300001_shared_bidding.sql
psql $env:AUTO_CELL_TEST_DATABASE_URL -v ON_ERROR_STOP=1 -f supabase/tests/bidding.sql
```

## Troubleshooting

- **Auction unavailable online:** apply the seed or create the server auction
  with the matching catalog ID. Local Sell listings are not automatically
  published as online auctions.
- **No live updates:** ensure `auctions` and `auction_participants` are in the
  `supabase_realtime` publication. The migration configures this.
- **Cannot sign in:** confirm the email and check the Email provider settings.
- **Bid response lost:** use **Check previous bid** while signed in to the same
  account. This checks the saved request safely, even after the auction ends.
  The auction result determines the winner.
- **Expired auction never closes:** enable `pg_cron`, run the scheduling script,
  and inspect Cron job execution history.
- **Connection errors:** check both configuration flags and project availability.
- **Android NDK errors:** install **NDK (Side by side) 27.0.12077973** through
  Android's SDK Manager. This is the version selected by the Android project.
- **Project paused:** free projects may pause after inactivity. Restore the
  project before a demonstration; check current [pricing](https://supabase.com/pricing).

Official references: [Flutter initialization](https://supabase.com/docs/reference/dart/initializing),
[database functions](https://supabase.com/docs/reference/dart/rpc),
[Realtime streams](https://supabase.com/docs/reference/dart/stream),
[row-level security](https://supabase.com/docs/guides/database/postgres/row-level-security),
and [Cron setup](https://supabase.com/docs/guides/cron/quickstart).
