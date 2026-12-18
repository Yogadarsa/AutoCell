# Shared bidding setup

Auto Cell's shared bidding backend is now **Supabase**.

Follow [SUPABASE_SETUP.md](SUPABASE_SETUP.md) for database setup, account
configuration, Flutter run/build flags, Realtime verification, and auction
settlement. Firebase and Firestore are not required.

The app uses a local demonstration when no Supabase configuration is supplied.
For persistent bids across devices, apply the included SQL migration and seed,
enable the closure schedule, and run with `SUPABASE_URL` and
`SUPABASE_ANON_KEY` (a publishable or legacy anon key).
