import 'package:boarding_house/features/auth/application/auth_controller.dart';
import 'package:boarding_house/features/auth/data/auth_repository.dart';
import 'package:boarding_house/features/auth/domain/auth_user.dart';
import 'package:boarding_house/features/auth/presentation/splash_screen.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_theme.dart';

const _owner = AuthUser(
  id: 'u1',
  role: UserRole.owner,
  email: 'o@x.com',
  name: 'Owen',
);

/// Offline-style failure: apiErrorMessage maps this to the
/// "Cannot reach the server…" copy asserted below.
DioException _offline() => DioException(
      requestOptions: RequestOptions(path: '/auth/me'),
      type: DioExceptionType.connectionError,
    );

/// Stub repository so the widget test drives restore outcomes directly —
/// no Dio/method-channel plumbing under the test's fake-async zone.
class _StubAuthRepository implements AuthRepository {
  _StubAuthRepository(this.onRestore);

  final Future<AuthUser?> Function(int call) onRestore;
  int restoreCalls = 0;
  int logoutCalls = 0;

  @override
  Future<AuthUser?> restoreSession() {
    restoreCalls++;
    return onRestore(restoreCalls);
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
  }

  @override
  Future<AuthUser> login({required String email, required String password}) =>
      throw UnimplementedError();

  @override
  Future<AuthUser> register({
    required String inviteCode,
    required String email,
    required String password,
    required String name,
    String? phone,
  }) =>
      throw UnimplementedError();

  @override
  Future<AuthUser> changePassword({
    required String currentPassword,
    required String newPassword,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> forgotPassword({required String email}) =>
      throw UnimplementedError();

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> verifyEmail({required String email, required String code}) =>
      throw UnimplementedError();

  @override
  Future<void> resendVerification({required String email}) =>
      throw UnimplementedError();

  @override
  Future<AuthUser> changeEmail({
    required String newEmail,
    required String password,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> deleteAccount({required String password}) =>
      throw UnimplementedError();
}

void main() {
  Future<ProviderContainer> pumpSplash(
    WidgetTester tester,
    _StubAuthRepository repo,
  ) async {
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: testLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SplashScreen(),
        ),
      ),
    );
    // Let the restore future settle and the splash rebuild.
    await tester.pump();
    await tester.pump();
    return container;
  }

  testWidgets('transient restore failure shows retry treatment, not a spinner',
      (tester) async {
    final repo = _StubAuthRepository((_) => Future.error(_offline()));
    await pumpSplash(tester, repo);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      find.text('Cannot reach the server. Check your connection and try again.'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);
  });

  testWidgets('Try again re-runs the restore and recovers to signed-in',
      (tester) async {
    final repo = _StubAuthRepository(
      (call) => call == 1 ? Future.error(_offline()) : Future.value(_owner),
    );
    final container = await pumpSplash(tester, repo);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(repo.restoreCalls, 2);
    final state = container.read(authControllerProvider);
    expect(state.hasError, isFalse);
    expect(state.valueOrNull?.id, 'u1');
    // Recovered: the error treatment is gone (router would now leave /splash).
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('Log out from the error state confirms, then signs out',
      (tester) async {
    final repo = _StubAuthRepository((_) => Future.error(_offline()));
    final container = await pumpSplash(tester, repo);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);

    // Dialog's confirm action (the page's button is now behind the barrier).
    await tester.tap(find.text('Log out').last);
    await tester.pump();
    await tester.pump();

    expect(repo.logoutCalls, 1);
    final state = container.read(authControllerProvider);
    expect(state.hasError, isFalse);
    expect(state.valueOrNull, isNull);
  });
}
