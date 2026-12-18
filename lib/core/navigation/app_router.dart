import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/search/filter_screen.dart';
import '../../features/ai_search/ai_search_screen.dart';
import '../../features/vehicle/vehicle_detail_screen.dart';
import '../../features/auctions/auction_detail_screen.dart';
import '../../features/sell/sell_screen.dart';
import '../../features/favorites/favorites_screen.dart';
import '../../features/compare/compare_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/my_listings_screen.dart';
import '../../features/profile/my_bids_screen.dart';
import '../../features/profile/won_auctions_screen.dart';
import '../../features/profile/notifications_screen.dart';
import '../../features/profile/settings_screen.dart';
import '../shell/main_shell.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellNavigatorKey =
    GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
    GoRoute(
      path: '/onboarding',
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    ShellRoute(
      navigatorKey: _shellNavigatorKey,
      builder: (context, state, child) => MainShell(child: child),
      routes: [
        GoRoute(
          path: '/home',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: HomeScreen()),
        ),
        GoRoute(
          path: '/search',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: SearchScreen()),
        ),
        GoRoute(
          path: '/sell',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: SellScreen()),
        ),
        GoRoute(
          path: '/favorites',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: FavoritesScreen()),
        ),
        GoRoute(
          path: '/profile',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: ProfileScreen()),
        ),
      ],
    ),
    GoRoute(
      path: '/ai-search',
      builder: (context, state) => const AiSearchScreen(),
    ),
    GoRoute(
      path: '/vehicle/:id',
      builder: (context, state) =>
          VehicleDetailScreen(vehicleId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/auction/:id',
      builder: (context, state) =>
          AuctionDetailScreen(vehicleId: state.pathParameters['id']!),
    ),
    GoRoute(path: '/filter', builder: (context, state) => const FilterScreen()),
    GoRoute(
      path: '/compare',
      builder: (context, state) => const CompareScreen(),
    ),
    GoRoute(
      path: '/my-listings',
      builder: (context, state) => const MyListingsScreen(),
    ),
    GoRoute(
      path: '/my-bids',
      builder: (context, state) => const MyBidsScreen(),
    ),
    GoRoute(
      path: '/won-auctions',
      builder: (context, state) => const WonAuctionsScreen(),
    ),
    GoRoute(
      path: '/notifications',
      builder: (context, state) => const NotificationsScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
  ],
);
