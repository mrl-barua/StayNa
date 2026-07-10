import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/widgets/auth_image.dart';
import '../data/auth_repository.dart';
import '../domain/auth_user.dart';

part 'auth_controller.g.dart';

@Riverpod(keepAlive: true)
class AuthController extends _$AuthController {
  @override
  Future<AuthUser?> build() {
    return ref.watch(authRepositoryProvider).restoreSession();
  }

  Future<void> login({required String email, required String password}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).login(
            email: email,
            password: password,
          ),
    );
  }

  Future<void> register({
    required String inviteCode,
    required String email,
    required String password,
    required String name,
    String? phone,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).register(
            inviteCode: inviteCode,
            email: email,
            password: password,
            name: name,
            phone: phone,
          ),
    );
  }

  /// Re-runs the cold-start session restore after a transient failure
  /// (offline / 5xx). The splash screen's retry button calls this: loading
  /// first so its spinner returns while the attempt is in flight. A genuine
  /// 401 inside [AuthRepository.restoreSession] still resolves to
  /// `AsyncData(null)`, so the router falls through to /login as usual.
  Future<void> retryRestore() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).restoreSession(),
    );
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
    _purgeAccountScopedCaches();
  }

  /// Drops local auth state without a server round-trip. Used by the API client
  /// when a token refresh fails (the session is already gone server-side) so the
  /// router redirects to login. Unlike [logout], it does not call the server.
  void signOutLocally() {
    state = const AsyncData(null);
    _purgeAccountScopedCaches();
  }

  /// Drops session-scoped caches so no previous user's data can be read after a
  /// sign-out. The account data providers (rooms/bills/tickets/payments/etc.)
  /// are all `autoDispose` and re-fetch on the next watch, but the
  /// auth-protected image bytes are keyed by path and could otherwise serve a
  /// previous user's decoded bytes from cache while still watched — so we
  /// explicitly invalidate that cache here. (`AuthController` itself is
  /// `keepAlive`, hence the manual purge rather than relying on disposal.)
  void _purgeAccountScopedCaches() {
    ref.invalidate(authImageBytesProvider);
  }

  /// Deletes the signed-in account (password-confirmed) and then purges local
  /// state exactly like [logout] — the repository has already wiped the
  /// tokens on the 204, and the server revoked every session. Failures
  /// rethrow with the session intact so the confirm screen shows the error.
  Future<void> deleteAccount({required String password}) async {
    await ref.read(authRepositoryProvider).deleteAccount(password: password);
    state = const AsyncData(null);
    _purgeAccountScopedCaches();
  }

  /// Applies the fresh user a successful password change returns (the server
  /// answers with a login-shaped payload), so the forced change-password
  /// redirect (`mustChangePassword`) releases without an extra /auth/me
  /// round-trip.
  void applyPasswordChanged(AuthUser user) {
    state = AsyncData(user);
  }

  /// Applies a server-returned user summary directly (e.g. the flat payload
  /// /auth/change-email answers with), so UI bound to the current user updates
  /// without an extra /auth/me round-trip.
  void applyUser(AuthUser user) {
    state = AsyncData(user);
  }

  /// Re-fetches /auth/me so UI bound to the current user (name, phone,
  /// avatar) updates after a self-service profile edit.
  Future<void> refreshUser() async {
    final user = await ref.read(authRepositoryProvider).restoreSession();
    state = AsyncData(user);
  }
}
