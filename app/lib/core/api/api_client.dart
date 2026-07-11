import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../l10n/gen/app_localizations.dart';

/// Dev-only default: the Android emulator's host loopback. Unreachable from a
/// physical device or a store build.
const _devDefaultApiBaseUrl = 'http://10.0.2.2:3001';

/// Override per environment: flutter run --dart-define=API_BASE_URL=http://...
/// Default targets the Android emulator loopback.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: _devDefaultApiBaseUrl,
);

/// The versioned API root every Dio instance talks to. API_BASE_URL stays
/// host-only (README/CLAUDE.md instructions pass a bare host, e.g. via
/// `adb reverse`), so the /v1 segment is composed here, once, instead of in
/// the env value — keeps dioProvider and refreshDioProvider from diverging.
const _apiV1BaseUrl = '$apiBaseUrl/v1';

/// Release builds must ship a real API host — the compiled-in default only
/// resolves from an Android emulator, so a release that kept it would install
/// fine and then time out on every request. Called at startup (before runApp)
/// to fail fast with an actionable message instead. Dev/profile builds keep
/// the emulator default as-is.
void requireConfiguredApiBaseUrl() {
  if (kReleaseMode && apiBaseUrl == _devDefaultApiBaseUrl) {
    throw StateError(
      'API_BASE_URL is not configured for this release build (still the '
      'emulator-only default $_devDefaultApiBaseUrl). Rebuild with '
      '--dart-define=API_BASE_URL=https://<your-api-host>.',
    );
  }
}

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
      baseUrl: _apiV1BaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );
  dio.interceptors.add(AuthInterceptor(ref, dio));
  return dio;
});

/// A bare Dio used ONLY by [AuthInterceptor] to call `/auth/refresh`. It must
/// have no [AuthInterceptor] of its own (else a 401 during refresh would
/// recurse). Pulled from a provider so tests can override the transport (swap
/// the adapter) and exercise the refresh happy-path / 4xx / 5xx branches.
///
/// Same timeouts as the main Dio: [AuthInterceptor] extends QueuedInterceptor,
/// so one hung `/auth/refresh` would otherwise block every queued 401 retry
/// indefinitely.
final refreshDioProvider = Provider<Dio>(
  (ref) => Dio(
    BaseOptions(
      baseUrl: _apiV1BaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ),
  ),
);

/// Attaches the access token and, on 401, attempts a single refresh-and-retry.
///
/// Extends [QueuedInterceptor] (not the plain [Interceptor]) so `onError` is
/// serialized: when N requests 401 concurrently, the first runs the refresh and
/// the rest wait, then retry with the freshly stored token — the refresh fires
/// exactly once.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor(this._ref, this._dio);

  final Ref _ref;
  final Dio _dio;

  /// Set once the session has been terminated (no refresh token, or the refresh
  /// itself 4xx'd). Subsequent queued 401s then short-circuit so the sign-out
  /// fires exactly once instead of once per concurrent request.
  bool _signedOut = false;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _ref.read(tokenStoreProvider).accessToken;
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
      // A fresh token means a (re-)login happened — clear the sign-out latch so
      // the next 401 can refresh again.
      _signedOut = false;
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
        _signedOut ||
        err.requestOptions.extra['retried'] == true) {
      return handler.next(err);
    }

    final store = _ref.read(tokenStoreProvider);

    // QueuedInterceptor serializes onError, so by the time a later request gets
    // here a previous one may have ALREADY refreshed the token. If the access
    // token in storage differs from the (stale) one this request sent, the
    // refresh already happened — retry directly instead of refreshing again.
    // This keeps the refresh single-flight (callCount == 1) even though the
    // queue runs each onError to completion in turn.
    final sentToken = _bearerOf(err.requestOptions.headers['Authorization']);
    final currentToken = await store.accessToken;
    final alreadyRefreshed =
        currentToken != null && currentToken != sentToken;

    if (!alreadyRefreshed) {
      final refreshed = await _tryRefresh();
      if (!refreshed) return handler.next(err);
    }

    final options = err.requestOptions..extra['retried'] = true;
    final token = await store.accessToken;
    options.headers['Authorization'] = 'Bearer $token';
    try {
      final response = await _dio.fetch(options);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// Extracts the raw token from a `Bearer <token>` header value (null-safe).
  String? _bearerOf(Object? header) {
    if (header is! String) return null;
    const prefix = 'Bearer ';
    return header.startsWith(prefix) ? header.substring(prefix.length) : header;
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
      final response = await _ref.read(refreshDioProvider).post(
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
  /// Latches [_signedOut] so any other queued 401s short-circuit and the
  /// sign-out fires exactly once.
  void _signOut() {
    _signedOut = true;
    _ref.read(authControllerProvider.notifier).signOutLocally();
  }
}

/// Human-readable message from an API error, for inline form errors.
///
/// Server-provided messages pass through verbatim (they are English today);
/// the network/generic fallbacks localize when an [AppLocalizations] is
/// supplied (`apiErrorMessage(e, context.l10n)`). The parameter is optional so
/// non-widget call sites keep working; they fall back to the English copy.
String apiErrorMessage(Object error, [AppLocalizations? l10n]) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['message'] != null) {
      final message = data['message'];
      return message is List ? message.join('\n') : message.toString();
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.connectionError) {
      return l10n?.errorNetwork ??
          'Cannot reach the server. Check your connection and try again.';
    }
  }
  return l10n?.errorGeneric ?? 'Something went wrong. Please try again.';
}
