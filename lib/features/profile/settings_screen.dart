import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/market.dart';
import '../../core/providers/auth_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authServiceProvider);
    final c = ref.watch(marketClient);
    final account = c?.auth.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Account settings')),
      body: ListView(
        children: [
          ListTile(
            title: Text(auth.displayName),
            subtitle: Text(
              auth.email ??
                  (auth.isDemo
                      ? 'Local demo'
                      : 'Sign in to manage your account'),
            ),
          ),
          if (account != null)
            for (final password in [false, true])
              ListTile(
                leading: Icon(
                  password ? Icons.lock_outline : Icons.person_outline,
                ),
                title: Text(password ? 'Change password' : 'Edit display name'),
                onTap: () async {
                  String value = '';
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(password ? 'New password' : 'Display name'),
                      content: TextField(
                        obscureText: password,
                        maxLength: password ? 128 : 60,
                        onChanged: (s) => value = s,
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true || !context.mounted) return;
                  String result = 'Account updated';
                  try {
                    if (value.trim().isEmpty ||
                        (password && value.length < 8) ||
                        account.id != c!.auth.currentUser?.id) {
                      throw const FormatException();
                    }
                    await c.auth.updateUser(
                      password
                          ? UserAttributes(password: value)
                          : UserAttributes(data: {'full_name': value.trim()}),
                    );
                    if (context.mounted) ref.invalidate(authStateProvider);
                  } catch (_) {
                    result = password
                        ? 'Unable to update. Use at least 8 characters and sign in again if required.'
                        : 'Could not save your name.';
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(result)));
                  }
                },
              ),
          const Divider(),
          const ListTile(
            title: Text('Listing privacy'),
            subtitle: Text(
              'Published vehicle photos, location and seller name are public. Only conversation participants can read messages.',
            ),
          ),
        ],
      ),
    );
  }
}
