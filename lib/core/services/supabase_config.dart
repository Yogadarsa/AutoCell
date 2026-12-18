import 'dart:convert';

/// Public client configuration supplied at build time. Never use a secret key.
class SupabaseConfig {
  final String url;
  final String publicKey;

  const SupabaseConfig({required this.url, required this.publicKey});

  static const environment = SupabaseConfig(
    url: String.fromEnvironment('SUPABASE_URL'),
    publicKey: String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: String.fromEnvironment('SUPABASE_ANON_KEY'),
    ),
  );

  bool get isProvided => url.isNotEmpty || publicKey.isNotEmpty;

  String? get validationError {
    if (!isProvided) return null;
    if (url.isEmpty || publicKey.isEmpty) {
      return 'Supabase needs both a project URL and a public key. '
          'See SUPABASE_SETUP.md.';
    }
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return 'The Supabase project URL is invalid. See SUPABASE_SETUP.md.';
    }
    if (publicKey.startsWith('sb_publishable_')) return null;
    // Legacy anon JWTs are public too. Check the role without logging the key.
    try {
      final parts = publicKey.split('.');
      if (parts.length == 3) {
        final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
        );
        if (payload is Map && payload['role'] == 'anon') return null;
      }
    } catch (_) {
      // Return the same actionable error for all unsupported key formats.
    }
    return 'Use a Supabase publishable or legacy anon key. '
        'Secret and service-role keys must never be used in the app.';
  }
}
