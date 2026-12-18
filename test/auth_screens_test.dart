import 'package:auto_cell/core/providers/auth_providers.dart';
import 'package:auto_cell/core/services/auth_service.dart';
import 'package:auto_cell/features/auth/login_screen.dart';
import 'package:auto_cell/features/auth/register_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _AccountService extends AuthService {
  _AccountService({this.failSignIn = false, this.needsConfirmation = false})
    : super.demo('unused');
  final bool failSignIn;
  final bool needsConfirmation;
  int signInCalls = 0;
  @override
  bool get isDemo => false;
  @override
  Future<void> signIn({required String email, required String password}) async {
    signInCalls++;
    if (failSignIn) throw const AuthException('Invalid login credentials');
  }

  @override
  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async => !needsConfirmation;
}

Future<void> _mount(
  WidgetTester tester,
  AuthService service, {
  String initial = '/login',
}) async {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/home',
        builder: (_, _) => const Scaffold(body: Text('Marketplace home')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authServiceProvider.overrideWithValue(service)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('rejected account credentials keep the user on login', (
    tester,
  ) async {
    final service = _AccountService(failSignIn: true);
    await _mount(tester, service);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'bidder@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong-password');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid login credentials'), findsOneWidget);
    expect(find.text('Marketplace home'), findsNothing);
    expect(service.signInCalls, 1);
  });

  testWidgets('successful sign-in opens the marketplace', (tester) async {
    await _mount(tester, _AccountService());
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'bidder@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'valid-password');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
    expect(find.text('Marketplace home'), findsOneWidget);
  });

  testWidgets('local demo has no pretend account sign-in', (tester) async {
    await _mount(tester, const AuthService.demo('demo-id'));
    final login = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Login'),
    );
    expect(login.onPressed, isNull);
    expect(find.text('Continue local demo'), findsOneWidget);
    await tester.ensureVisible(find.text('Continue local demo'));
    await tester.tap(find.text('Continue local demo'));
    await tester.pumpAndSettle();
    expect(find.text('Marketplace home'), findsOneWidget);
  });

  testWidgets('registration requiring confirmation does not grant access', (
    tester,
  ) async {
    await _mount(
      tester,
      _AccountService(needsConfirmation: true),
      initial: '/register',
    );
    final inputs = find.byType(TextFormField);
    await tester.enterText(inputs.at(0), 'A Bidder');
    await tester.enterText(inputs.at(1), 'bidder@example.com');
    await tester.enterText(inputs.at(2), 'valid-password');
    await tester.enterText(inputs.at(3), 'valid-password');
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Register'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Register'));
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text('Marketplace home'), findsNothing);
  });
}
