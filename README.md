# Auto Cell

A Flutter second-hand vehicle marketplace with browsing, comparisons,
seller listings, photos, saved vehicles, messaging and realtime bidding through Supabase.

## Build the submitted Android app

Extract the full source archive, then open the AutoCell directory containing
pubspec.yaml. The repository snapshot is also available as AutoCell.bundle
next to that directory. To recover the Git checkout instead, run
`git clone AutoCell.bundle AutoCell-git` and open AutoCell-git.

Use Flutter 3.32.1 (Dart 3.8.1), Git, JDK 21, the Android SDK with platform
35, Android SDK command-line tools, build tools and NDK 27.0.12077973.
The Gradle wrapper selects Gradle 8.12. Make Flutter available on PATH.
The first build needs internet access to resolve dependencies. Run
`flutter doctor -v` and resolve any Android SDK or Java issues. If Android
licenses are pending, review them with `flutter doctor --android-licenses`.

Run these commands from the directory containing pubspec.yaml.

```powershell
flutter pub get
flutter build apk --release --dart-define-from-file=supabase.online.json
```

The output is `build/app/outputs/flutter-apk/app-release.apk`. This is a
universal release build for Android 6.0 (API 23) or later. The Gradle release
configuration uses the developer debug signing key for coursework. A rebuild
on another computer may use a different key. Signing keys are not included.

Install the provided APK on an Android device, or connect a device with USB
debugging enabled and use the Android SDK platform tools from the project root.

```powershell
adb devices
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Open auto_cell and browse the catalog. For shared actions use separate
registered buyer and seller accounts. Confirm email if prompted. The included
JSON contains only the project URL and publishable client key. The connected
build requires network access. No database changes are needed to compile.
For a separate backend see SUPABASE_SETUP.md. For optional model search see
AI_SEARCH_SETUP.md. No AI provider credential is needed to compile or browse.

## Run

For the connected Auto Cell project, use the public settings in this folder.

```powershell
flutter run -d chrome --web-port=3000 --dart-define-from-file=supabase.online.json
flutter build apk --release --dart-define-from-file=supabase.online.json
```

For a local demo, omit the settings file.

```powershell
flutter pub get
flutter run -d chrome
```

Without Supabase configuration, the app uses the original local sample catalog.
Local bids stay in memory and are not shared across devices.

The connected catalog reflects current database records. Listings, photos
and auction status can change. To build a self-contained sample catalog for
demonstration, use `flutter build apk --release` without the JSON file.

To connect online bidding, follow [SUPABASE_SETUP.md](SUPABASE_SETUP.md). It
includes the database migrations, server auction closing,
email/password accounts and build-time configuration. Firebase is not required.
Apply the migrations in order for online use. The
[listing management migration](supabase/migrations/202612170001_listing_management.sql)
enables safe upload retries. The
[auction deletion migration](supabase/migrations/202612170002_delete_auction_listings.sql)
lets sellers delete auctions with no bids. Buyers and sellers arrange payment
and pickup directly in Messages. The app does not process payments.

## Checks

```powershell
flutter analyze --no-pub
flutter test --no-pub
```

Database validation and concurrency-safe bid logic are in
[`supabase/`](supabase/); database test instructions are in the setup guide.
The Windows demo uses a loopback server for OpenRouter AI search. See
[AI_SEARCH_SETUP.md](AI_SEARCH_SETUP.md) for running it and deploying the
Supabase Edge Function.
