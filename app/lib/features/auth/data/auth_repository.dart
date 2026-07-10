import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/auth_user.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(dioProvider),
    ref.watch(tokenStoreProvider),
  ),
);

class AuthRepository {
  AuthRepository(this._dio, this._tokens);

  final Dio _dio;
  final TokenStore _tokens;

  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    return _persistSession(response.data as Map<String, dynamic>);
  }

  Future<AuthUser> register({
    required String inviteCode,
    required String email,
    required String password,
    required String name,
    String? phone,
  }) async {
    final response = await _dio.post(
      '/auth/register',
      data: {
        'inviteCode': inviteCode,
        'email': email,
        'password': password,
        'name': name,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      },
    );
    return _persistSession(response.data as Map<String, dynamic>);
  }

  /// Restores the session from stored tokens; null when not logged in.
  Future<AuthUser?> restoreSession() async {
    if (await _tokens.accessToken == null &&
        await _tokens.refreshToken == null) {
      return null;
    }
    try {
      final response = await _dio.get('/auth/me');
      return AuthUser.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _tokens.clear();
        return null;
      }
      rethrow;
    }
  }

  /// Changes the signed-in user's password. The server revokes every other
  /// session and answers with a fresh token pair (same shape as login), which
  /// is persisted so THIS device stays signed in.
  Future<AuthUser> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _dio.post(
      '/auth/change-password',
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
    return _persistSession(response.data as Map<String, dynamic>);
  }

  /// Emails a 6-digit password-reset code (valid 15 minutes). The server
  /// always answers 200 so the response never reveals whether the email is
  /// registered.
  Future<void> forgotPassword({required String email}) async {
    await _dio.post('/auth/forgot-password', data: {'email': email});
  }

  /// Redeems an emailed reset [code] for a new password. Failures are a 400
  /// with a generic "Invalid or expired code" message.
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _dio.post(
      '/auth/reset-password',
      data: {'email': email, 'code': code, 'newPassword': newPassword},
    );
  }

  /// Redeems the emailed 6-digit verification [code]. Failures are a 400 with
  /// a generic "Invalid or expired code" message.
  Future<void> verifyEmail({required String email, required String code}) async {
    await _dio.post('/auth/verify-email', data: {'email': email, 'code': code});
  }

  /// Re-sends the verification code. The server always answers 200 so the
  /// response never reveals whether the email is registered/unverified.
  Future<void> resendVerification({required String email}) async {
    await _dio.post('/auth/resend-verification', data: {'email': email});
  }

  /// Corrects a typo'd registration email (unverified accounts only). The
  /// server re-sends the code to [newEmail] and answers with the updated flat
  /// user summary (no tokens — the session stays as-is). 409 when the current
  /// email is already verified or [newEmail] is taken; 400 on wrong password.
  Future<AuthUser> changeEmail({
    required String newEmail,
    required String password,
  }) async {
    final response = await _dio.post(
      '/auth/change-email',
      data: {'newEmail': newEmail, 'password': password},
    );
    return AuthUser.fromJson(response.data as Map<String, dynamic>);
  }

  /// Deletes (anonymizes) the signed-in account, password-confirmed. On the
  /// 204 the local tokens are wiped — the server has already revoked every
  /// session, so keeping them could only produce confusing 401s. Failures
  /// (400 wrong password, 409 move-out preconditions) rethrow with tokens
  /// intact so the confirm screen can surface the message.
  Future<void> deleteAccount({required String password}) async {
    await _dio.delete('/auth/account', data: {'password': password});
    await _tokens.clear();
  }

  /// Signs out instantly: the local session is wiped first (fast, works
  /// offline) so navigation never waits on the network; server-side
  /// revocation then fires in the background, best-effort. The access token
  /// is captured before the wipe so the background call still authenticates.
  Future<void> logout() async {
    final token = await _tokens.accessToken;
    await _tokens.clear();
    unawaited(
      _dio
          .post(
            '/auth/logout',
            options: Options(
              headers: {if (token != null) 'Authorization': 'Bearer $token'},
            ),
          )
          .then<void>((_) {})
          // Best effort: offline or already-revoked sessions are fine.
          .catchError((Object _) {}),
    );
  }

  Future<AuthUser> _persistSession(Map<String, dynamic> data) async {
    await _tokens.save(
      access: data['accessToken'] as String,
      refresh: data['refreshToken'] as String,
    );
    return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
  }
}
