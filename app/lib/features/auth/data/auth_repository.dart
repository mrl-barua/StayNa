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

  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } catch (_) {
      // best effort: local sign-out must succeed even when offline
    }
    await _tokens.clear();
  }

  Future<AuthUser> _persistSession(Map<String, dynamic> data) async {
    await _tokens.save(
      access: data['accessToken'] as String,
      refresh: data['refreshToken'] as String,
    );
    return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
  }
}
