import 'package:auto_cell/core/models/models.dart';
import 'package:auto_cell/core/services/bid_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late LocalBidRepository repository;
  late Vehicle vehicle;

  setUp(() async {
    now = DateTime.utc(2030, 1, 1, 12);
    vehicle = _auction(now.add(const Duration(hours: 1)));
    repository = LocalBidRepository(userId: 'me', now: () => now);
    await repository.seed([vehicle]);
  });
  tearDown(() => repository.dispose());

  BidRequest bid(double amount, {String user = 'me', String? requestId}) =>
      BidRequest(
        vehicleId: vehicle.id,
        amount: amount,
        userId: user,
        // A caller cannot override the configured minimum increment/reserve.
        minIncrement: 0,
        reservePrice: 0,
        seed: AuctionState.seed(vehicle),
        requestId: requestId,
      );

  test('rejects invalid amounts without changing the auction', () async {
    for (final amount in [double.nan, double.infinity, -1.0, 0.0, 110.001]) {
      expect((await repository.placeBid(bid(amount))).success, isFalse);
    }
    final snapshot = await repository.watchAuctions().first;
    expect(snapshot[vehicle.id]!.bidCount, 0);
    expect(snapshot[vehicle.id]!.currentBid, 100);
  });

  test(
    'simultaneous equal bids accept one, using stored auction terms',
    () async {
      final results = await Future.wait([
        repository.placeBid(bid(110)),
        repository.placeBid(bid(110, user: 'other')),
      ]);
      expect(results.where((result) => result.success), hasLength(1));
      final state = (await repository.watchAuctions().first)[vehicle.id]!;
      expect(state.bidCount, 1);
      expect(state.currentBid, 110);
      expect(state.reserveMet, isFalse);
    },
  );

  test(
    'a bid at the exact deadline is rejected and the auction closes',
    () async {
      now = vehicle.auctionEndTime!;
      final result = await repository.placeBid(bid(110));
      expect(result.success, isFalse);
      final state = (await repository.watchAuctions().first)[vehicle.id]!;
      expect(state.status, 'closed');
      expect(state.winnerId, isNull);
      expect(state.bidCount, 0);
    },
  );

  test('closing below reserve does not assign a winner', () async {
    expect((await repository.placeBid(bid(110))).success, isTrue);
    now = vehicle.auctionEndTime!;
    final state = (await repository.watchAuctions().first)[vehicle.id]!;
    expect(state.status, 'closed');
    expect(state.highestBidderId, 'me');
    expect(state.winnerId, isNull);
  });

  test('closing at reserve assigns the highest authenticated bidder', () async {
    expect((await repository.placeBid(bid(120))).success, isTrue);
    now = vehicle.auctionEndTime!;
    final state = (await repository.watchAuctions().first)[vehicle.id]!;
    expect(state.status, 'closed');
    expect(state.winnerId, 'me');
  });

  test(
    'retrying an accepted UUID after expiry does not duplicate the bid',
    () async {
      const requestId = '00000000-0000-4000-8000-000000000001';
      final request = bid(120, requestId: requestId);
      expect((await repository.placeBid(request)).success, isTrue);
      now = vehicle.auctionEndTime!;
      final retry = await repository.placeBid(request);
      expect(retry.success, isTrue);
      expect(retry.state!.bidCount, 1);
      expect(retry.state!.status, 'closed');
      expect(retry.state!.bidHistory.single.id, requestId);
      expect(
        (await repository.placeBid(bid(130, requestId: requestId))).success,
        isFalse,
      );
    },
  );

  test('participation is retained beyond fifty newer bids', () async {
    await repository.placeBid(bid(110));
    for (var index = 0; index < 60; index++) {
      expect(
        (await repository.placeBid(
          bid(120 + index * 10, user: 'other'),
        )).success,
        isTrue,
      );
    }
    expect(await repository.watchMyAuctionIds().first, {vehicle.id});
    final state = (await repository.watchAuctions().first)[vehicle.id]!;
    expect(state.bidHistory, hasLength(61));
  });

  test(
    'a stream delivers its snapshot followed by a newly placed bid',
    () async {
      final snapshots = repository.watchAuctions().take(2).toList();
      await repository.placeBid(bid(120));
      final values = await snapshots;
      expect(values.first[vehicle.id]!.bidCount, 0);
      expect(values.last[vehicle.id]!.bidCount, 1);
    },
  );

  test(
    'unavailable shared backend reports errors and cannot accept bids',
    () async {
      final unavailable = UnavailableBidRepository('Backend unavailable');
      expect(unavailable.isShared, isTrue);
      await expectLater(
        unavailable.watchAuctions(),
        emitsError(isA<StateError>()),
      );
      final result = await unavailable.placeBid(bid(120));
      expect(result.success, isFalse);
      expect(result.message, 'Backend unavailable');
    },
  );

  test(
    'Supabase rows preserve server deadlines, identities and monetary values',
    () {
      final state = AuctionState.fromMap('auction-1', {
        'current_bid': '12500.50',
        'bid_count': 2,
        'reserve_met': true,
        'ends_at': '2030-01-01T14:00:00+02:00',
        'minimum_increment': '25.50',
        'status': 'closed',
        'highest_bidder_id': 'me',
        'winner_id': 'me',
        'bid_history': [
          {
            'id': 'old',
            'user_id': 'other',
            'amount': 12475,
            'created_at': '2030-01-01T11:00:00Z',
          },
          {
            'id': 'new',
            'user_id': 'me',
            'amount': '12500.50',
            'created_at': '2030-01-01T11:01:00Z',
          },
        ],
      });
      expect(state.currentBid, 12500.50);
      expect(state.endsAt, DateTime.utc(2030, 1, 1, 12));
      expect(state.minimumIncrement, 25.50);
      expect(state.bidHistory.first.id, 'new');
      expect(state.bidHistory.first.userId, 'me');
      final restored = AuctionState.fromMap(state.vehicleId, state.toMap());
      expect(restored.endsAt, state.endsAt);
      expect(restored.winnerId, 'me');
      expect(restored.status, 'closed');
      expect(restored.bidHistory.first.amount, 12500.50);
    },
  );
}

Vehicle _auction(DateTime endsAt) => Vehicle(
  id: 'auction-1',
  brand: 'Demo',
  model: 'Car',
  year: 2020,
  price: 100,
  mileage: 1000,
  fuelType: 'Petrol',
  transmission: 'Manual',
  engine: '1.0',
  power: 75,
  bodyType: 'Hatchback',
  color: 'Blue',
  location: 'Kochi',
  description: 'Test auction',
  images: [],
  condition: const VehicleCondition(
    exterior: 'Good',
    interior: 'Good',
    engine: 'Good',
    tyres: '80%',
    accidentHistory: 'None',
  ),
  saleType: SaleType.auction,
  seller: const Seller(
    id: 'seller',
    name: 'Seller',
    rating: 5,
    memberSince: 2020,
  ),
  currentBid: 100,
  bidCount: 0,
  bidHistory: [],
  minimumIncrement: 10,
  reservePrice: 120,
  reserveMet: false,
  auctionEndTime: endsAt,
);
