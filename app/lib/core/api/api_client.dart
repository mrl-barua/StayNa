import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/auth/application/auth_controller.dart';

/// Override per environment: flutter run --dart-define=API_BASE_URL=http://...
/// Default targets the Android emulator loopback.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:3001',
);

final secureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

final tokenStoreProvider = Provider<TokenStore>(
  (ref) => TokenStore(ref.watch(secureStorageProvider)),
);

class TokenStore {
  TokenStore(this._storage);

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  final FlutterSecureStorage _storage;

  Future<String?> get accessToken => _storage.read(key: _accessKey);
  Future<String?> get refreshToken => _storage.read(key: _refreshKey);

  Future<void> save({required String access, required String refresh}) async {
    await _storage.write(key: _accessKey, value: access);
    await _storage.write(key: _refreshKey, value: refresh);
  }

  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }
}

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );
  dio.interceptors.add(AuthInterceptor(ref, dio));
  return dio;
});

/// Attaches the access token and, on 401, attempts a single refresh-and-retry.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._ref, this._dio);

  final Ref _ref;
  final Dio _dio;
  Future<bool>? _refreshing;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _ref.read(tokenStoreProvider).accessToken;
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final isAuthCall =
        err.requestOptions.path.startsWith('/auth/login') ||
        err.requestOptions.path.startsWith('/auth/refresh') ||
        err.requestOptions.path.startsWith('/auth/register');
    if (err.response?.statusCode != 401 ||
        isAuthCall ||
        err.requestOptions.extra['retried'] == true) {
      return handler.next(err);
    }

    _refreshing ??= _tryRefresh();
    final refreshed = await _refreshing!;
    _refreshing = null;

    if (!refreshed) return handler.next(err);

    final options = err.requestOptions..extra['retried'] = true;
    final token = await _ref.read(tokenStoreProvider).accessToken;
    options.headers['Authorization'] = 'Bearer $token';
    try {
      final response = await _dio.fetch(options);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  Future<bool> _tryRefresh() async {
    final store = _ref.read(tokenStoreProvider);
    final refresh = await store.refreshToken;
    if (refresh == null) {
      // A request 401'd but there's no refresh token — treat as signed out.
      await store.clear();
      _signOut();
      return false;
    }
    try {
      final response = await Dio(BaseOptions(baseUrl: apiBaseUrl)).post(
        '/auth/refresh',
        data: {'refreshToken': refresh},
      );
      final data = response.data as Map<String, dynamic>;
      await store.save(
        access: data['accessToken'] as String,
        refresh: data['refreshToken'] as String,
      );
      return true;
    } on DioException catch (e) {
      // A 4xx means the refresh token is invalid/expired/revoked → the session is
      // over: clear tokens and drop app auth state so the router shows login. A
      // transient network error (no response, or 5xx) must NOT log the user out —
      // keep the tokens so a later attempt can still succeed.
      final status = e.response?.statusCode;
      if (status != null && status >= 400 && status < 500) {
        await store.clear();
        _signOut();
      }
      return false;
    } catch (_) {
      // Unexpected, non-HTTP error — fail safe without discarding the session.
      return false;
    }
  }

  /// Drops local auth state (no server call) so the router redirects to login.
  void _signOut() {
    _ref.read(authControllerProvider.notifier).signOutLocally();
  }
}

/// Human-readable message from an API error, for inline form errors.
String apiErrorMessage(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['message'] != null) {
      final message = data['message'];
      return message is List ? message.join('\n') : message.toString();
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.connectionError) {
      return 'Cannot reach the server. Check your connection and try again.';
    }
  }
  return 'Something went wrong. Please try again.';
}
