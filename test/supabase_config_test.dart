import 'dart:convert';

import 'package:auto_cell/core/services/supabase_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only a wholly absent configuration selects demo mode', () {
    const absent = SupabaseConfig(url: '', publicKey: '');
    const partial = SupabaseConfig(
      url: 'https://example.supabase.co',
      publicKey: '',
    );
    expect(absent.isProvided, isFalse);
    expect(partial.isProvided, isTrue);
    expect(partial.validationError, isNotNull);
  });

  test('public keys accepted and secret/service role keys rejected', () {
    String jwt(String role) =>
        'header.${base64Url.encode(utf8.encode(jsonEncode({'role': role})))}.signature';
    for (final key in ['sb_publishable_test', jwt('anon')]) {
      expect(
        SupabaseConfig(
          url: 'https://example.supabase.co',
          publicKey: key,
        ).validationError,
        isNull,
      );
    }
    for (final key in ['sb_secret_test', jwt('service_role'), 'invalid']) {
      expect(
        SupabaseConfig(
          url: 'https://example.supabase.co',
          publicKey: key,
        ).validationError,
        isNotNull,
      );
    }
  });

  test(
    'rejects URL credentials and invalid schemes without echoing secrets',
    () {
      const key = 'sb_publishable_test';
      for (final url in [
        'invalid',
        'file:///secret',
        'https://user:password@example.com',
        'https://example.com?secret=private',
      ]) {
        final error = SupabaseConfig(url: url, publicKey: key).validationError;
        expect(error, isNotNull);
        expect(error, isNot(contains('password')));
        expect(error, isNot(contains('private')));
      }
    },
  );
}
