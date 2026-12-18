import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../mock/mock_data.dart';
import '../services/bid_repository.dart';
import '../services/ai_search_service.dart';
import 'auth_providers.dart';
import '../market.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

// ============================
// Shared Bidding Backend
// ============================

/// The active bid backend. Overridden in `main()` with either a
/// Supabase-backed (shared across all viewers) or an explicit demo repository.
final bidRepositoryProvider = Provider<BidRepository>((ref) {
  // Safe default; `main()` overrides this before the app runs.
  final repo = LocalBidRepository();
  ref.onDispose(repo.dispose);
  return repo;
});

/// Account identity updates immediately after sign-in or sign-out.
final currentUserIdProvider = Provider<String>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.valueOrNull ??
      ref.watch(authServiceProvider).userId ??
      'Guest';
});

/// Live stream of shared auction states (current bid, bid count, reserve,
/// history), keyed by vehicle id. Updates in real time for every viewer.
final auctionStatesProvider = StreamProvider<Map<String, AuctionState>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(bidRepositoryProvider).watchAuctions();
});

/// Participation is read from the backend rather than inferred from the
/// bounded recent-bid preview shown on an auction detail screen.
final myAuctionIdsProvider = StreamProvider<Set<String>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(bidRepositoryProvider).watchMyAuctionIds();
});

// ============================
// AI Search (open-source LLM)
// ============================

/// Natural-language search through the AI server, with a keyword fallback.
final aiSearchServiceProvider = Provider<AiSearchService>((ref) {
  final service = AiSearchService(supabase: ref.watch(marketClient));
  ref.onDispose(service.dispose);
  return service;
});

// ============================
// Vehicle Providers
// ============================
final vehiclesProvider = StateNotifierProvider<VehiclesNotifier, List<Vehicle>>(
  (ref) {
    final c = ref.watch(marketClient);
    if (c == null) {
      return ref.watch(authServiceProvider).isDemo
          ? VehiclesNotifier()
          : VehiclesNotifier(null, []);
    }
    final rows = ref.watch(listingsFeed).valueOrNull ?? [];
    final saved = ref.watch(savedFeed).asData?.value ?? {};
    final notifier = VehiclesNotifier(
      c,
      [
        for (final r in rows)
          if (r['sold'] == false && r['deleted_at'] == null) fromListing(r, c),
      ].map((v) => v.copyWith(isFavorite: saved.contains(v.id))).toList(),
    );
    notifier.applyAuctionStates(
      ref.read(auctionStatesProvider).valueOrNull ?? {},
    );
    return notifier;
  },
);

class VehiclesNotifier extends StateNotifier<List<Vehicle>> {
  final SupabaseClient? client;
  VehiclesNotifier([this.client, List<Vehicle>? initial])
    : super(initial ?? MockData.vehicles);

  /// Add a newly created listing (from the Sell flow) to the catalog so it
  /// appears in My Listings and across browse/search immediately.
  void addListing(Vehicle vehicle) {
    state = [vehicle, ...state];
  }

  Future<void> toggleFavorite(String vehicleId) async {
    final c = client;
    if (c != null && c.auth.currentUser != null) {
      try {
        if (state.firstWhere((v) => v.id == vehicleId).isFavorite) {
          await c
              .from('market_saved')
              .delete()
              .eq('user_id', c.auth.currentUser!.id)
              .eq('vehicle_id', vehicleId);
        } else {
          await c.from('market_saved').insert({'vehicle_id': vehicleId});
        }
      } catch (_) {
        return;
      }
      return;
    }
    state = [
      for (final v in state)
        if (v.id == vehicleId) v.copyWith(isFavorite: !v.isFavorite) else v,
    ];
  }

  /// Overlay the shared auction state (from the bidding backend) onto the
  /// local catalog so that every screen watching [vehiclesProvider] shows the
  /// same live bids to every viewer.
  void applyAuctionStates(Map<String, AuctionState> states) {
    if (states.isEmpty) return;
    var changed = false;
    final next = [
      for (final v in state)
        if (states.containsKey(v.id))
          () {
            final s = states[v.id]!;
            if (v.currentBid == s.currentBid &&
                v.bidCount == s.bidCount &&
                v.reserveMet == s.reserveMet &&
                v.auctionEndTime == s.endsAt &&
                v.minimumIncrement == s.minimumIncrement &&
                v.auctionStatus == s.status &&
                v.highestBidderId == s.highestBidderId &&
                v.winnerId == s.winnerId &&
                (v.bidHistory?.length ?? 0) == s.bidHistory.length &&
                (v.bidHistory?.isEmpty ?? true
                    ? s.bidHistory.isEmpty
                    : s.bidHistory.isNotEmpty &&
                          v.bidHistory!.first.id == s.bidHistory.first.id)) {
              return v; // no change, avoid rebuild churn
            }
            changed = true;
            return v.copyWith(
              currentBid: s.currentBid,
              bidCount: s.bidCount,
              reserveMet: s.reserveMet,
              bidHistory: s.bidHistory,
              auctionEndTime: s.endsAt,
              minimumIncrement: s.minimumIncrement,
              auctionStatus: s.status,
              highestBidderId: s.highestBidderId,
              winnerId: s.winnerId,
            );
          }()
        else
          v,
    ];
    if (changed) state = next;
  }

  List<Vehicle> getFavorites() {
    return state.where((v) => v.isFavorite).toList();
  }

  List<Vehicle> getAuctions() {
    return state.where((v) => v.saleType == SaleType.auction).toList();
  }

  List<Vehicle> searchVehicles(String query) {
    if (query.isEmpty) return state;
    final q = query.toLowerCase();
    return state.where((v) {
      return v.brand.toLowerCase().contains(q) ||
          v.model.toLowerCase().contains(q) ||
          v.variant.toLowerCase().contains(q) ||
          v.bodyType.toLowerCase().contains(q) ||
          v.fuelType.toLowerCase().contains(q) ||
          v.transmission.toLowerCase().contains(q) ||
          v.location.toLowerCase().contains(q);
    }).toList();
  }

  List<Vehicle> filterVehicles({
    String? brand,
    double? minPrice,
    double? maxPrice,
    int? yearFrom,
    int? yearTo,
    int? maxMileage,
    String? fuelType,
    String? transmission,
    String? bodyType,
    String? location,
    SaleType? saleType,
  }) {
    return state.where((v) {
      if (brand != null && brand.isNotEmpty && v.brand != brand) return false;
      final price = v.isAuction ? (v.currentBid ?? v.price) : v.price;
      if (minPrice != null && price < minPrice) return false;
      if (maxPrice != null && price > maxPrice) return false;
      if (yearFrom != null && v.year < yearFrom) return false;
      if (yearTo != null && v.year > yearTo) return false;
      if (maxMileage != null && v.mileage > maxMileage) return false;
      if (fuelType != null && fuelType.isNotEmpty && v.fuelType != fuelType) {
        return false;
      }
      if (transmission != null &&
          transmission.isNotEmpty &&
          v.transmission != transmission) {
        return false;
      }
      if (bodyType != null && bodyType.isNotEmpty && v.bodyType != bodyType) {
        return false;
      }
      if (location != null && location.isNotEmpty && v.location != location) {
        return false;
      }
      if (saleType != null && v.saleType != saleType) return false;
      return true;
    }).toList();
  }

  Vehicle? getVehicleById(String id) {
    try {
      return state.firstWhere((v) => v.id == id);
    } catch (_) {
      return null;
    }
  }
}

// ============================
// Favorites Provider
// ============================
final favoritesProvider = Provider<List<Vehicle>>((ref) {
  final vehicles = ref.watch(vehiclesProvider);
  return vehicles.where((v) => v.isFavorite).toList();
});

// ============================
// Navigation Index
// ============================
final bottomNavIndexProvider = StateProvider<int>((ref) => 0);

// ============================
// Notifications Provider
// ============================
final notificationsProvider = StateProvider<List<AppNotification>>((ref) {
  if (ref.watch(marketClient) == null) return MockData.notifications;
  final uid = ref.watch(currentUserIdProvider);
  final messages = ref.watch(chatFeed).asData?.value ?? [];
  final ids = ref.watch(myAuctionIdsProvider).asData?.value ?? {};
  final states = ref.watch(auctionStatesProvider).asData?.value ?? {};
  return [
    for (final m in messages)
      if (m['recipient'] == uid)
        AppNotification(
          id: m['id'],
          title: 'New message',
          message: m['body'],
          timestamp: DateTime.parse(m['created_at']).toLocal(),
          type: NotificationType.message,
        ),
    for (final a in states.values)
      if (ids.contains(a.vehicleId) && a.bidHistory.isNotEmpty)
        AppNotification(
          id: a.vehicleId,
          title: a.status == 'closed'
              ? (a.winnerId == uid ? 'Auction won' : 'Auction closed')
              : a.highestBidderId == uid
              ? 'You are leading'
              : 'You were outbid',
          message:
              '€${a.currentBid.toStringAsFixed(2)} · See My Bids for details',
          timestamp: a.bidHistory.first.timestamp.toLocal(),
          type: NotificationType.bid,
        ),
  ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));
});

// ============================
// Search State
// ============================
final searchQueryProvider = StateProvider<String>((ref) => '');
final searchFiltersProvider = StateProvider<Map<String, dynamic>>((ref) => {});

// ============================
// Sell Vehicle State
// ============================
final sellStepProvider = StateProvider<int>((ref) => 0);

// ============================
// Compare Vehicles
// ============================
final compareVehiclesProvider = StateProvider<List<Vehicle>>((ref) => []);
