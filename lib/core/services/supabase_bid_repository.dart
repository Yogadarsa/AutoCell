import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import 'bid_repository.dart';

/// Shared auction state. Only the database RPC may accept or settle bids.
class SupabaseBidRepository extends BidRepository {
  SupabaseBidRepository(this._client);

  final SupabaseClient _client;

  @override
  bool get isShared => true;

  @override
  Stream<Map<String, AuctionState>> watchAuctions() => _client
      .from('auctions')
      .stream(primaryKey: ['vehicle_id'])
      .map(
        (rows) => {
          for (final row in rows)
            row['vehicle_id'] as String: _decodeAuction(
              row['vehicle_id'] as String,
              row,
            ),
        },
      );

  @override
  Stream<Set<String>> watchMyAuctionIds() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return Stream.value(<String>{});
    return _client
        .from('auction_participants')
        .stream(primaryKey: ['vehicle_id', 'user_id'])
        .eq('user_id', userId)
        .map((rows) => rows.map((row) => row['vehicle_id'] as String).toSet());
  }

  /// The SQL migration/admin seed is the only source of auction terms.
  @override
  Future<void> seed(List<Vehicle> auctionVehicles) async {}

  @override
  Future<BidResult> placeBid(BidRequest request) async {
    if (_client.auth.currentUser == null) {
      return const BidResult.failure('Sign in before placing a bid.');
    }
    if (!validBidAmount(request.amount)) {
      return const BidResult.failure(
        'Enter a positive bid with no more than two decimal places.',
      );
    }
    final requestId = request.requestId ?? const Uuid().v4();
    try {
      final response = await _client.rpc(
        'place_bid',
        params: {
          'p_vehicle_id': request.vehicleId,
          'p_amount': (request.amount * 100).round() / 100,
          'p_request_id': requestId,
        },
      );
      if (response is! Map) {
        return const BidResult.failure(
          'The bid response could not be verified. Retry the same bid.',
        );
      }
      final state = _decodeAuction(
        request.vehicleId,
        Map<String, dynamic>.from(response),
      );
      return BidResult.success(state);
    } on PostgrestException catch (error) {
      if (error.code == 'P0001') return BidResult.failure(error.message);
      if (error.code == '42501' || error.code == 'PGRST301') {
        return const BidResult.failure('Sign in again before placing a bid.');
      }
      return const BidResult.failure(
        'The bidding service is unavailable. Retry the same bid shortly.',
      );
    } on FormatException {
      return const BidResult.failure(
        'The bid response could not be verified. Retry the same bid.',
      );
    } catch (_) {
      return const BidResult.failure(
        'Could not confirm the bid. Check your connection and retry the same bid.',
      );
    }
  }
}

AuctionState _decodeAuction(String vehicleId, Map<String, dynamic> row) {
  if (row['vehicle_id'] != vehicleId ||
      row['current_bid'] == null ||
      row['bid_count'] == null ||
      row['ends_at'] == null ||
      row['minimum_increment'] == null ||
      row['reserve_met'] is! bool ||
      row['bid_history'] is! List ||
      (row['status'] != 'open' && row['status'] != 'closed')) {
    throw const FormatException('Incomplete auction response');
  }
  final state = AuctionState.fromMap(vehicleId, row);
  if (state.currentBid < 0 ||
      state.bidCount < 0 ||
      state.minimumIncrement <= 0) {
    throw const FormatException('Invalid auction response');
  }
  return state;
}
