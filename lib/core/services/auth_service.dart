import 'package:supabase_flutter/supabase_flutter.dart';

/// Account identity is supplied by Supabase Auth; demo identities stay local.
class AuthService {
  final SupabaseClient? _client;
  final String? _demoId;
  final String? unavailableMessage;

  const AuthService.demo(String userId)
    : _demoId = userId,
      _client = null,
      unavailableMessage = null;

  const AuthService.supabase(SupabaseClient client)
    : _client = client,
      _demoId = null,
      unavailableMessage = null;

  const AuthService.unavailable(String message)
    : unavailableMessage = message,
      _client = null,
      _demoId = null;

  bool get isDemo => _demoId != null;
  bool get isConfigured => !isDemo;
  String? get userId => _client?.auth.currentUser?.id ?? _demoId;
  String? get email => _client?.auth.currentUser?.email;

  String get displayName {
    if (isDemo) return 'Demo bidder';
    final name = _client?.auth.currentUser?.userMetadata?['full_name'];
    if (name is String && name.trim().isNotEmpty) return name.trim();
    return email?.split('@').first ?? 'Guest';
  }

  Stream<String?> get userIds => Stream<String?>.multi((listener) {
    final client = _client;
    // Subscribe before taking the snapshot so sign-in/sign-out cannot be lost
    // between the initial identity and the broadcast subscription.
    final subscription = client?.auth.onAuthStateChange.listen(
      (event) => listener.add(event.session?.user.id),
      onError: listener.addError,
      onDone: listener.close,
    );
    listener.add(userId);
    if (subscription == null) {
      listener.close();
    } else {
      listener.onCancel = subscription.cancel;
    }
  });

  SupabaseClient get _onlineClient {
    final client = _client;
    if (client == null) {
      throw StateError(
        unavailableMessage ??
            'Accounts become available after connecting Supabase. '
                'You can continue in local demo mode.',
      );
    }
    return client;
  }

  Future<void> signIn({required String email, required String password}) async {
    await _onlineClient.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Returns false when email confirmation is required before signing in.
  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _onlineClient.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': name.trim()},
    );
    return response.session != null;
  }

  Future<void> signOut() async {
    final client = _client;
    if (client != null) await client.auth.signOut(scope: SignOutScope.local);
  }
}
