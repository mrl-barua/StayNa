import 'package:riverpod_annotation/riverpod_annotation.dart';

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

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
  }

  /// Drops local auth state without a server round-trip. Used by the API client
  /// when a token refresh fails (the session is already gone server-side) so the
  /// router redirects to login. Unlike [logout], it does not call the server.
  void signOutLocally() {
    state = const AsyncData(null);
  }

  /// Re-fetches /auth/me so UI bound to the current user (name, phone,
  /// avatar) updates after a self-service profile edit.
  Future<void> refreshUser() async {
    final user = await ref.read(authRepositoryProvider).restoreSession();
    state = AsyncData(user);
  }
}
