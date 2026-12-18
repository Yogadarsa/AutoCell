import 'dart:async';
import 'dart:convert';

import 'package:auto_cell/core/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'online identity follows confirmed account sign-in and sign-out',
    () async {
      final requests = <http.Request>[];
      final client = SupabaseClient(
        'https://example.supabase.co',
        'public-test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          requests.add(request);
          if (request.url.path == '/auth/v1/token') {
            return http.Response(
              jsonEncode({
                'access_token': 'test-token',
                'refresh_token': 'test-refresh-token',
                'token_type': 'bearer',
                'expires_in': 3600,
                'user': {
                  'id': 'real-account-id',
                  'aud': 'authenticated',
                  'email': 'bidder@example.com',
                  'created_at': '2030-01-01T00:00:00Z',
                  'user_metadata': {'full_name': 'A Bidder'},
                },
              }),
              200,
              request: request,
            );
          }
          return http.Response('{}', 200, request: request);
        }),
      );
      addTearDown(client.dispose);
      final service = AuthService.supabase(client);
      final identities = StreamIterator(service.userIds);
      addTearDown(identities.cancel);
      expect(await identities.moveNext(), isTrue);
      expect(identities.current, isNull);
      await service.signIn(
        email: ' bidder@example.com ',
        password: 'test-password',
      );
      expect(await identities.moveNext(), isTrue);
      expect(identities.current, 'real-account-id');
      expect(service.userId, 'real-account-id');
      expect(service.displayName, 'A Bidder');
      expect(jsonDecode(requests.first.body)['email'], 'bidder@example.com');
      await service.signOut();
      expect(await identities.moveNext(), isTrue);
      expect(identities.current, isNull);
      expect(service.userId, isNull);
    },
  );
}
