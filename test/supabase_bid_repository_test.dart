import 'dart:convert';

import 'package:auto_cell/core/models/models.dart';
import 'package:auto_cell/core/services/bid_repository.dart';
import 'package:auto_cell/core/services/supabase_bid_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late SupabaseClient client;
  late SupabaseBidRepository repository;
  late List<http.Request> calls;
  late http.Response Function(http.Request) rpcResponse;

  setUp(() {
    calls = [];
    rpcResponse = (_) => http.Response(jsonEncode(_auctionRow), 200);
    client = SupabaseClient(
      'https://example.supabase.co',
      'public-test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        if (request.url.path == '/auth/v1/token') {
          return http.Response(
            jsonEncode({
              'access_token': 'test-token',
              'refresh_token': 'test-refresh-token',
              'token_type': 'bearer',
              'expires_in': 3600,
              'user': {
                'id': 'account-id',
                'aud': 'authenticated',
                'email': 'bidder@example.com',
                'created_at': '2030-01-01T00:00:00Z',
              },
            }),
            200,
          );
        }
        calls.add(request);
        final response = rpcResponse(request);
        return http.Response(
          response.body,
          response.statusCode,
          headers: response.headers,
          request: request,
        );
      }),
    );
    repository = SupabaseBidRepository(client);
  });
  tearDown(() => client.dispose());

  Future<void> signIn() => client.auth.signInWithPassword(
    email: 'bidder@example.com',
    password: 'test-password',
  );

  test(
    'unsigned bidders are rejected before making a database request',
    () async {
      final result = await repository.placeBid(_request());
      expect(result.success, isFalse);
      expect(result.message, contains('Sign in'));
      expect(calls, isEmpty);
      expect(await repository.watchMyAuctionIds().first, isEmpty);
    },
  );

  test(
    'RPC sends only auction, amount and stable UUID, never client authority',
    () async {
      await signIn();
      final result = await repository.placeBid(_request());
      expect(result.success, isTrue);
      expect(result.state!.highestBidderId, 'account-id');
      expect(result.state!.endsAt, DateTime.utc(2030, 1, 2));
      expect(calls.single.url.path, '/rest/v1/rpc/place_bid');
      expect(jsonDecode(calls.single.body), {
        'p_vehicle_id': 'auction-1',
        'p_amount': 120.0,
        'p_request_id': '00000000-0000-4000-8000-000000000001',
      });
    },
  );

  test(
    'server rejections are shown without claiming the bid succeeded',
    () async {
      await signIn();
      rpcResponse = (_) => http.Response(
        jsonEncode({
          'code': 'P0001',
          'message': 'This auction has ended.',
          'details': null,
          'hint': null,
        }),
        400,
      );
      final result = await repository.placeBid(_request());
      expect(result.success, isFalse);
      expect(result.message, 'This auction has ended.');
      expect(result.state, isNull);
    },
  );

  test('network uncertainty keeps the UUID available for safe retry', () async {
    await signIn();
    rpcResponse = (_) => throw http.ClientException('connection lost');
    final request = _request();
    expect((await repository.placeBid(request)).success, isFalse);
    rpcResponse = (_) => http.Response(jsonEncode(_auctionRow), 200);
    expect((await repository.placeBid(request)).success, isTrue);
    expect(calls.map((call) => jsonDecode(call.body)['p_request_id']).toSet(), {
      request.requestId,
    });
  });

  test('online seed never uploads caller-provided auction terms', () async {
    await repository.seed([]);
    expect(calls, isEmpty);
    expect(repository.isShared, isTrue);
  });

  test('floating arithmetic is serialized as a currency amount', () async {
    await signIn();
    final original = _request();
    await repository.placeBid(
      BidRequest(
        vehicleId: original.vehicleId,
        amount: 0.1 + 0.2,
        userId: original.userId,
        minIncrement: original.minIncrement,
        reservePrice: original.reservePrice,
        seed: original.seed,
        requestId: original.requestId,
      ),
    );
    expect(jsonDecode(calls.single.body)['p_amount'], 0.3);
  });

  test(
    'a malformed success response is never reported as an accepted bid',
    () async {
      await signIn();
      rpcResponse = (_) => http.Response('{}', 200);
      final result = await repository.placeBid(_request());
      expect(result.success, isFalse);
      expect(result.message, contains('could not be verified'));
    },
  );
}

BidRequest _request() => const BidRequest(
  vehicleId: 'auction-1',
  amount: 120,
  userId: 'forged-client-user',
  minIncrement: 0,
  reservePrice: 0,
  requestId: '00000000-0000-4000-8000-000000000001',
  seed: AuctionState(
    vehicleId: 'auction-1',
    currentBid: 0,
    bidCount: 0,
    reserveMet: true,
    bidHistory: [],
  ),
);

final _auctionRow = {
  'vehicle_id': 'auction-1',
  'current_bid': 120,
  'bid_count': 1,
  'reserve_met': true,
  'minimum_increment': 10,
  'status': 'open',
  'ends_at': '2030-01-02T00:00:00Z',
  'highest_bidder_id': 'account-id',
  'winner_id': null,
  'bid_history': [
    {
      'id': '00000000-0000-4000-8000-000000000001',
      'user_id': 'account-id',
      'amount': 120,
      'created_at': '2030-01-01T12:00:00Z',
    },
  ],
};
