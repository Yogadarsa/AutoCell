import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:auto_cell/core/mock/mock_data.dart';
import 'package:auto_cell/core/models/models.dart';
import 'package:auto_cell/core/providers/providers.dart';
import 'package:auto_cell/core/services/bid_repository.dart';
import 'package:auto_cell/features/auctions/auction_detail_screen.dart';
import 'package:auto_cell/features/profile/my_bids_screen.dart';
import 'package:auto_cell/features/profile/won_auctions_screen.dart';

final _actorProvider = StateProvider<String>((ref) => 'my-account');
final _auctionsProvider = StateProvider<Map<String, AuctionState>>((ref) => {});

class _SharedRepository extends BidRepository {
  _SharedRepository({this.onBid});

  final Future<BidResult> Function(BidRequest)? onBid;

  @override
  bool get isShared => true;

  @override
  Stream<Map<String, AuctionState>> watchAuctions() => Stream.value({});

  @override
  Stream<Set<String>> watchMyAuctionIds() => Stream.value({});

  @override
  Future<void> seed(List<Vehicle> vehicles) async {}

  @override
  Future<BidResult> placeBid(BidRequest request) async => onBid == null
      ? const BidResult.failure('Unexpected bid in a read-only UI test')
      : await onBid!(request);
}

Future<void> _mount(
  WidgetTester tester,
  Widget screen, {
  required Map<String, AuctionState> auctions,
  Set<String> participating = const {},
  BidRepository? repository,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1500));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bidRepositoryProvider.overrideWithValue(
          repository ?? _SharedRepository(),
        ),
        _auctionsProvider.overrideWith((ref) => auctions),
        currentUserIdProvider.overrideWith((ref) => ref.watch(_actorProvider)),
        auctionStatesProvider.overrideWith(
          (ref) => Stream.value(ref.watch(_auctionsProvider)),
        ),
        myAuctionIdsProvider.overrideWith((ref) => Stream.value(participating)),
      ],
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('an unconfirmed accepted bid can be checked after the deadline', (
    tester,
  ) async {
    final vehicle = MockData.auctionVehicles.first;
    final auction = AuctionState.seed(
      vehicle,
    ).copyWith(endsAt: DateTime.now().add(const Duration(hours: 1)));
    final requests = <BidRequest>[];
    final amount = auction.currentBid + auction.minimumIncrement;
    final repository = _SharedRepository(
      onBid: (request) async {
        requests.add(request);
        return requests.length == 1
            ? const BidResult.failure(
                'The connection ended before confirmation.',
              )
            : BidResult.success(
                auction.copyWith(currentBid: amount, status: 'closed'),
              );
      },
    );
    await _mount(
      tester,
      AuctionDetailScreen(vehicleId: vehicle.id),
      auctions: {vehicle.id: auction},
      repository: repository,
    );
    await tester.enterText(find.byType(TextField), amount.toStringAsFixed(2));
    await tester.tap(find.text('Place Bid'));
    await tester.pump();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(AuctionDetailScreen)),
    );
    container.read(_auctionsProvider.notifier).state = {
      vehicle.id: auction.copyWith(
        endsAt: DateTime.now().subtract(const Duration(seconds: 1)),
      ),
    };
    await tester.pump();
    await tester.pump();
    expect(find.text('AUCTION ENDED'), findsOneWidget);
    await tester.tap(find.text('Check previous bid'));
    await tester.pump();

    expect(requests, hasLength(2));
    expect(requests.last.requestId, requests.first.requestId);
    expect(requests.last.amount, requests.first.amount);
    expect(requests.last.userId, requests.first.userId);
    expect(find.text('Bid Placed Successfully!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'account changes ignore an old result and cannot replay its request',
    (tester) async {
      final vehicle = MockData.auctionVehicles.first;
      final auction = AuctionState.seed(
        vehicle,
      ).copyWith(endsAt: DateTime.now().add(const Duration(hours: 1)));
      final requests = <BidRequest>[];
      final oldResult = Completer<BidResult>();
      final repository = _SharedRepository(
        onBid: (request) {
          requests.add(request);
          return requests.length == 1
              ? oldResult.future
              : Future.value(
                  const BidResult.failure('Could not confirm this bid.'),
                );
        },
      );
      await _mount(
        tester,
        AuctionDetailScreen(vehicleId: vehicle.id),
        auctions: {vehicle.id: auction},
        repository: repository,
      );
      final amount = (auction.currentBid + auction.minimumIncrement)
          .toStringAsFixed(2);
      await tester.enterText(find.byType(TextField), amount);
      await tester.tap(find.text('Place Bid'));
      await tester.pump();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AuctionDetailScreen)),
      );
      container.read(_actorProvider.notifier).state = 'another-account';
      await tester.pump();
      expect(find.text('Check previous bid'), findsNothing);
      await tester.enterText(find.byType(TextField), amount);
      await tester.tap(find.text('Place Bid'));
      await tester.pump();
      oldResult.complete(BidResult.success(auction));
      await tester.pump();
      expect(find.text('Bid Placed Successfully!'), findsNothing);
      expect(find.text('Check previous bid'), findsOneWidget);
      await tester.tap(find.text('Check previous bid'));
      await tester.pump();

      expect(requests, hasLength(3));
      expect(requests[0].userId, 'my-account');
      expect(requests[1].userId, 'another-account');
      expect(requests[1].requestId, isNot(requests[0].requestId));
      expect(requests[2].requestId, requests[1].requestId);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('a delayed RPC response cannot overwrite newer realtime state', (
    tester,
  ) async {
    final vehicle = MockData.auctionVehicles.first;
    final auction = AuctionState.seed(
      vehicle,
    ).copyWith(endsAt: DateTime.now().add(const Duration(hours: 1)));
    final response = Completer<BidResult>();
    await _mount(
      tester,
      AuctionDetailScreen(vehicleId: vehicle.id),
      auctions: {vehicle.id: auction},
      repository: _SharedRepository(onBid: (_) => response.future),
    );
    final amount = auction.currentBid + auction.minimumIncrement;
    await tester.enterText(find.byType(TextField), amount.toStringAsFixed(2));
    await tester.tap(find.text('Place Bid'));
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AuctionDetailScreen)),
    );
    final newer = auction.copyWith(
      currentBid: amount + auction.minimumIncrement,
      status: 'closed',
      highestBidderId: 'another-account',
      winnerId: 'another-account',
    );
    container.read(_auctionsProvider.notifier).state = {vehicle.id: newer};
    container.read(vehiclesProvider.notifier).applyAuctionStates({
      vehicle.id: newer,
    });
    await tester.pump();
    await tester.pump();
    response.complete(BidResult.success(auction.copyWith(currentBid: amount)));
    await tester.pump();

    final catalogState = container
        .read(vehiclesProvider)
        .firstWhere((v) => v.id == vehicle.id);
    expect(catalogState.currentBid, newer.currentBid);
    expect(catalogState.auctionStatus, 'closed');
    expect(catalogState.winnerId, 'another-account');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('retrying an unconfirmed bid reuses its request identity', (
    tester,
  ) async {
    final vehicle = MockData.auctionVehicles.first;
    final auction = AuctionState.seed(
      vehicle,
    ).copyWith(endsAt: DateTime.now().add(const Duration(hours: 1)));
    final requests = <BidRequest>[];
    final repository = _SharedRepository(
      onBid: (request) async {
        requests.add(request);
        return const BidResult.failure(
          'The bid could not be confirmed. Try again.',
        );
      },
    );
    await _mount(
      tester,
      AuctionDetailScreen(vehicleId: vehicle.id),
      auctions: {vehicle.id: auction},
      repository: repository,
    );
    await tester.enterText(
      find.byType(TextField),
      (auction.currentBid + auction.minimumIncrement).toStringAsFixed(2),
    );
    await tester.tap(find.text('Place Bid'));
    await tester.pump();
    await tester.tap(find.text('Place Bid'));
    await tester.pump();

    expect(requests, hasLength(2));
    expect(requests.first.requestId, isNotEmpty);
    expect(requests.last.requestId, requests.first.requestId);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'expired server deadline disables bidding despite the catalog deadline',
    (tester) async {
      final vehicle = MockData.auctionVehicles.first;
      final auction = AuctionState.seed(vehicle).copyWith(
        endsAt: DateTime.now().subtract(const Duration(seconds: 1)),
        status: 'open',
      );
      await _mount(
        tester,
        AuctionDetailScreen(vehicleId: vehicle.id),
        auctions: {vehicle.id: auction},
      );

      expect(find.text('AUCTION ENDED'), findsOneWidget);
      expect(
        find.text('Bidding has ended. Confirming the final result…'),
        findsOneWidget,
      );
      final placeButton = tester.widget<ElevatedButton>(
        find
            .ancestor(
              of: find.text('Place Bid'),
              matching: find.byType(ElevatedButton),
            )
            .first,
      );
      expect(placeButton.onPressed, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'catalog auctions cannot accept shared bids until published on the server',
    (tester) async {
      final vehicle = MockData.auctionVehicles.first;
      await _mount(
        tester,
        AuctionDetailScreen(vehicleId: vehicle.id),
        auctions: {},
      );

      expect(
        find.text('This vehicle is not available for online bidding yet.'),
        findsOneWidget,
      );
      expect(find.text('Place Bid'), findsNothing);
      expect(find.text('Recent Bid History'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('My Bids uses participation and the real highest bidder', (
    tester,
  ) async {
    final vehicles = MockData.auctionVehicles.take(3).toList();
    final future = DateTime.now().add(const Duration(hours: 1));
    final auctions = {
      vehicles[0].id: AuctionState.seed(
        vehicles[0],
      ).copyWith(endsAt: future, highestBidderId: 'my-account'),
      vehicles[1].id: AuctionState.seed(
        vehicles[1],
      ).copyWith(endsAt: future, highestBidderId: 'someone-else'),
      vehicles[2].id: AuctionState.seed(
        vehicles[2],
      ).copyWith(endsAt: future, highestBidderId: 'my-account'),
    };
    await _mount(
      tester,
      const MyBidsScreen(),
      auctions: auctions,
      participating: {vehicles[0].id, vehicles[1].id},
    );

    expect(find.text('Leading (1)'), findsOneWidget);
    expect(find.text('Outbid (1)'), findsOneWidget);
    expect(find.text('Ended (0)'), findsOneWidget);
    expect(find.text(vehicles[0].fullTitle), findsOneWidget);
    expect(find.text(vehicles[2].fullTitle), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Won Auctions displays only the authenticated server winner', (
    tester,
  ) async {
    final vehicles = MockData.auctionVehicles.take(2).toList();
    final auctions = {
      vehicles[0].id: AuctionState.seed(
        vehicles[0],
      ).copyWith(status: 'closed', winnerId: 'someone-else'),
      vehicles[1].id: AuctionState.seed(
        vehicles[1],
      ).copyWith(status: 'closed', winnerId: 'my-account'),
    };
    await _mount(tester, const WonAuctionsScreen(), auctions: auctions);

    expect(find.text(vehicles[1].fullTitle), findsOneWidget);
    expect(find.text(vehicles[0].fullTitle), findsNothing);
    expect(find.text('Winner confirmed'), findsOneWidget);
    expect(find.text('Payment Verified'), findsNothing);
    expect(find.text('Certificate'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
