import 'dart:async';

import 'package:uuid/uuid.dart';

import '../models/models.dart';

/// The client chooses only the auction, amount and retry identifier online.
/// Other fields are retained for the explicitly local demo implementation.
class BidRequest {
  final String vehicleId;
  final double amount;
  final String userId;
  final double minIncrement;
  final double? reservePrice;
  final AuctionState seed;

  /// Reuse this UUID when retrying an uncertain network response.
  final String? requestId;

  const BidRequest({
    required this.vehicleId,
    required this.amount,
    required this.userId,
    required this.minIncrement,
    required this.reservePrice,
    required this.seed,
    this.requestId,
  });
}

class BidResult {
  final bool success;
  final String message;
  final AuctionState? state;

  const BidResult.success(this.state) : success = true, message = 'Bid placed';
  const BidResult.failure(this.message) : success = false, state = null;
}

abstract class BidRepository {
  bool get isShared;

  Stream<Map<String, AuctionState>> watchAuctions();

  /// Participated auctions, including bids older than the public preview.
  Stream<Set<String>> watchMyAuctionIds();

  /// Seed only the local demo. Online auctions are provisioned by an admin.
  Future<void> seed(List<Vehicle> auctionVehicles);

  Future<BidResult> placeBid(BidRequest request);

  void dispose() {}
}

/// Keeps an explicitly selected online backend unavailable on startup failure.
/// It never turns a failed shared bid into an apparently successful local bid.
class UnavailableBidRepository extends BidRepository {
  UnavailableBidRepository(this.message);

  final String message;

  @override
  bool get isShared => true;

  @override
  Stream<Map<String, AuctionState>> watchAuctions() =>
      Stream.error(StateError(message));

  @override
  Stream<Set<String>> watchMyAuctionIds() => Stream.error(StateError(message));

  @override
  Future<void> seed(List<Vehicle> auctionVehicles) async {}

  @override
  Future<BidResult> placeBid(BidRequest request) async =>
      BidResult.failure(message);
}

/// An in-memory demonstration backend, used only without Supabase config.
class LocalBidRepository extends BidRepository {
  LocalBidRepository({this.userId = 'Guest', DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final String userId;
  final DateTime Function() _now;
  final Map<String, AuctionState> _states = {};
  final Map<String, double?> _reservePrices = {};
  final Map<String, ({String vehicleId, String userId, double amount})>
  _requests = {};
  final StreamController<Map<String, AuctionState>> _controller =
      StreamController<Map<String, AuctionState>>.broadcast();
  Timer? _timer;

  @override
  bool get isShared => false;

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(Map<String, AuctionState>.unmodifiable(_states));
    }
  }

  bool _settleExpired() {
    var changed = false;
    for (final entry in _states.entries.toList()) {
      final state = entry.value;
      if (state.status == 'open' &&
          state.endsAt != null &&
          !state.endsAt!.isAfter(_now())) {
        _states[entry.key] = state.copyWith(
          status: 'closed',
          winnerId: state.reserveMet ? state.highestBidderId : null,
        );
        changed = true;
      }
    }
    return changed;
  }

  @override
  Stream<Map<String, AuctionState>> watchAuctions() {
    // Subscribe in the same synchronous turn as the snapshot so no bid can
    // be lost between the initial event and listening for later events.
    return Stream<Map<String, AuctionState>>.multi((listener) {
      if (_settleExpired()) _emit();
      listener.add(Map<String, AuctionState>.unmodifiable(_states));
      final subscription = _controller.stream.listen(
        listener.add,
        onError: listener.addError,
        onDone: listener.close,
      );
      listener.onCancel = subscription.cancel;
    });
  }

  @override
  Stream<Set<String>> watchMyAuctionIds() => watchAuctions().map(
    (states) => {
      for (final entry in states.entries)
        if (entry.value.bidHistory.any((bid) => bid.userId == userId))
          entry.key,
    },
  );

  @override
  Future<void> seed(List<Vehicle> auctionVehicles) async {
    for (final vehicle in auctionVehicles) {
      _states.putIfAbsent(vehicle.id, () => AuctionState.seed(vehicle));
      _reservePrices.putIfAbsent(vehicle.id, () => vehicle.reservePrice);
    }
    _settleExpired();
    if (_states.values.any((state) => state.endsAt != null)) {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (_settleExpired()) _emit();
      });
    }
    _emit();
  }

  @override
  Future<BidResult> placeBid(BidRequest request) async {
    if (!validBidAmount(request.amount)) {
      return const BidResult.failure(
        'Enter a positive bid with no more than two decimal places.',
      );
    }
    if (request.userId.isEmpty || request.userId == 'Guest') {
      return const BidResult.failure('Sign in before placing a bid.');
    }
    final amount = (request.amount * 100).round() / 100;
    final requestId = request.requestId ?? const Uuid().v4();
    final previousRequest = _requests[requestId];
    if (previousRequest != null) {
      if (previousRequest.vehicleId != request.vehicleId ||
          previousRequest.userId != request.userId ||
          previousRequest.amount != amount) {
        return const BidResult.failure(
          'This bid identifier has already been used for another bid.',
        );
      }
      if (_settleExpired()) _emit();
      return BidResult.success(_states[request.vehicleId]);
    }
    if (_settleExpired()) _emit();
    final current = _states[request.vehicleId];
    if (current == null || current.endsAt == null) {
      return const BidResult.failure(
        'This auction is not available for bidding.',
      );
    }
    if (current.status != 'open' || !current.endsAt!.isAfter(_now())) {
      return const BidResult.failure('This auction has ended.');
    }
    final minimum = current.currentBid + current.minimumIncrement;
    if (amount < minimum) {
      return BidResult.failure(
        'Minimum bid must be at least €${minimum.toStringAsFixed(2)}.',
      );
    }
    final reservePrice = _reservePrices[request.vehicleId];
    final updated = current.copyWith(
      currentBid: amount,
      bidCount: current.bidCount + 1,
      reserveMet: reservePrice == null || amount >= reservePrice,
      highestBidderId: request.userId,
      bidHistory: [
        BidEntry(
          id: requestId,
          userId: request.userId,
          amount: amount,
          timestamp: _now(),
        ),
        ...current.bidHistory,
      ],
    );
    _requests[requestId] = (
      vehicleId: request.vehicleId,
      userId: request.userId,
      amount: amount,
    );
    _states[request.vehicleId] = updated;
    _emit();
    return BidResult.success(updated);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.close();
  }
}

/// Match the database's supported monetary range and currency precision.
bool validBidAmount(double amount) =>
    amount.isFinite &&
    amount > 0 &&
    amount <= 999999999999.99 &&
    (amount * 100 - (amount * 100).roundToDouble()).abs() < 0.0001;
