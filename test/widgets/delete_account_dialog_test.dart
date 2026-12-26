import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:niyata/app/app_config.dart';
import 'package:niyata/design_system/design_system.dart';
import 'package:niyata/services/auth_service.dart';
import 'package:niyata/widgets/delete_account_dialog.dart';

class _StubGoogleProvider implements GoogleIdentityProvider {
  bool signedOut = false;

  @override
  Future<GoogleAuthCredentials?> signIn({
    required String serverClientId,
  }) async => null;

  @override
  Future<void> signOut() async {
    signedOut = true;
  }
}

class _StubSupabaseAuth implements SupabaseAuthAdapter {
  NiyataUser? user = const NiyataUser(id: 'user-1', email: 'test@niyata.app');
  Future<void> Function()? onDelete;

  @override
  NiyataUser? get currentUser => user;

  @override
  Stream<NiyataUser?> get onAuthStateChanged => const Stream.empty();

  @override
  Future<NiyataUser?> signInWithGoogleIdToken({
    required String idToken,
    String? accessToken,
  }) async => null;

  @override
  Future<void> sendEmailOtp({required String email}) async {}

  @override
  Future<NiyataUser?> verifyEmailOtp({
    required String email,
    required String token,
  }) async => null;

  @override
  Future<void> signOut() async {
    user = null;
  }

  @override
  Future<void> deleteAccount() async {
    if (onDelete != null) {
      await onDelete!();
    }
    user = null;
  }
}

void main() {
  Widget buildTestApp(AuthService authService, {VoidCallback? onFallback}) {
    return MaterialApp(
      theme: NiyataDesignTheme.buildThemeData(),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => DeleteAccountDialog.show(
                context,
                authService: authService,
                accountEmail: 'test@niyata.app',
                onFallbackSupport: onFallback ?? () {},
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('Delete Account button stays disabled until DELETE is typed', (
    tester,
  ) async {
    final stub = _StubSupabaseAuth();
    final auth = AuthService(
      config: const AppConfig(),
      googleProvider: _StubGoogleProvider(),
      supabaseAuth: stub,
    );

    await tester.pumpWidget(buildTestApp(auth));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Delete account?'), findsOneWidget);
    final deleteBtn = tester.widget<NiyataButton>(
      find.widgetWithText(NiyataButton, 'Delete Account'),
    );
    expect(deleteBtn.onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'DELETE');
    await tester.pump();

    final enabledBtn = tester.widget<NiyataButton>(
      find.widgetWithText(NiyataButton, 'Delete Account'),
    );
    expect(enabledBtn.onPressed, isNotNull);
  });

  testWidgets('Successful deletion clears auth state and closes dialog', (
    tester,
  ) async {
    final stub = _StubSupabaseAuth();
    final google = _StubGoogleProvider();
    final auth = AuthService(
      config: const AppConfig(),
      googleProvider: google,
      supabaseAuth: stub,
    );

    await tester.pumpWidget(buildTestApp(auth));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'delete');
    await tester.pump();
    final deleteFinder = find.widgetWithText(NiyataButton, 'Delete Account');
    await tester.ensureVisible(deleteFinder);
    await tester.tap(deleteFinder);
    await tester.pumpAndSettle();

    expect(find.text('Delete account?'), findsNothing);
    expect(auth.isAuthenticated, isFalse);
    expect(google.signedOut, isTrue);
  });

  testWidgets('Dialog discloses no automatic transfer and handles failure', (
    tester,
  ) async {
    final stub = _StubSupabaseAuth()
      ..onDelete = () async {
        throw Exception('network failure');
      };
    final auth = AuthService(
      config: const AppConfig(),
      googleProvider: _StubGoogleProvider(),
      supabaseAuth: stub,
    );
    var fallbackTapped = false;

    await tester.pumpWidget(
      buildTestApp(auth, onFallback: () => fallbackTapped = true),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('do not automatically transfer'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'DELETE');
    await tester.pump();
    final deleteFinder = find.widgetWithText(NiyataButton, 'Delete Account');
    await tester.ensureVisible(deleteFinder);
    await tester.tap(deleteFinder);
    await tester.pumpAndSettle();

    expect(find.text('Email Support Instead'), findsOneWidget);
    await tester.ensureVisible(find.text('Email Support Instead'));
    await tester.tap(find.text('Email Support Instead'));
    await tester.pumpAndSettle();

    expect(fallbackTapped, isTrue);
  });
}
