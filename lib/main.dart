import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'core/theme/app_theme.dart';
import 'core/navigation/app_router.dart';
import 'core/providers/providers.dart';
import 'core/providers/auth_providers.dart';
import 'core/services/auth_service.dart';
import 'core/services/bid_repository.dart';
import 'core/services/supabase_bid_repository.dart';
import 'core/services/supabase_config.dart';
import 'core/mock/mock_data.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set system UI overlay style for European luxury automotive aesthetic
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  final (bidRepository, authService) = await _createServices();

  runApp(
    ProviderScope(
      overrides: [
        bidRepositoryProvider.overrideWithValue(bidRepository),
        authServiceProvider.overrideWithValue(authService),
      ],
      child: const AutoCellApp(),
    ),
  );
}

Future<(BidRepository, AuthService)> _createServices() async {
  const config = SupabaseConfig.environment;
  if (!config.isProvided) {
    final demoId = await _resolveDemoId();
    final repository = LocalBidRepository(userId: demoId);
    await repository.seed(MockData.auctionVehicles);
    return (repository, AuthService.demo(demoId));
  }
  final error = config.validationError;
  if (error != null) {
    return (UnavailableBidRepository(error), AuthService.unavailable(error));
  }
  try {
    await Supabase.initialize(
      url: config.url,
      publishableKey: config.publicKey,
    );
    final client = Supabase.instance.client;
    return (SupabaseBidRepository(client), AuthService.supabase(client));
  } catch (_) {
    const message =
        'Online bidding could not initialize. '
        'Check the project connection and restart the app.';
    return (
      UnavailableBidRepository(message),
      const AuthService.unavailable(message),
    );
  }
}

Future<String> _resolveDemoId() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    const key = 'autocell_demo_bidder_id';
    var id = prefs.getString(key);
    if (id == null || id.isEmpty) {
      id = 'Demo_${const Uuid().v4()}';
      await prefs.setString(key, id);
    }
    return id;
  } catch (_) {
    return 'Demo_${const Uuid().v4()}';
  }
}

class AutoCellApp extends ConsumerWidget {
  const AutoCellApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep the local catalog in sync with the shared bidding backend so every
    // screen (home, search, favorites, auction detail, my bids…) shows the
    // same live bids to every viewer.
    ref.listen(auctionStatesProvider, (previous, next) {
      next.whenData(
        (states) =>
            ref.read(vehiclesProvider.notifier).applyAuctionStates(states),
      );
    });

    return MaterialApp.router(
      title: 'Auto Cell - Automobile Marketplace',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      routerConfig: appRouter,
    );
  }
}
