import 'package:boarding_house/core/api/api_client.dart';
import 'package:boarding_house/features/auth/application/auth_controller.dart';
import 'package:boarding_house/features/auth/domain/auth_user.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/fake_secure_storage.dart';

/// Fake [AuthController] that records sign-outs instead of touching the network.
/// Overriding the provider keeps the real interceptor pointed at a controllable
/// notifier, and its [build] returns immediately (no `restoreSession` call).
class FakeAuthController extends AuthController {
  int signOutCount = 0;

  @override
  Future<AuthUser?> build() async => null;

  @override
  void signOutLocally() {
    signOutCount++;
    super.signOutLocally();
  }
}

/// Builds a container whose `dioProvider` Dio uses [adapter], whose
/// `authControllerProvider` is the returned [FakeAuthController], and whose
/// `refreshDioProvider` (the `/auth/refresh` transport) uses [refreshAdapter]
/// when supplied — so refresh behavior + callCount are assertable without the
/// network.
({
  ProviderContainer container,
  FakeAuthController auth,
  Dio dio,
  FakeAdapter? refresh,
}) _harness(
  FakeAdapter adapter, {
  FakeAdapter? refreshAdapter,
}) {
  final auth = FakeAuthController();
  final container = ProviderContainer(
    overrides: [
      authControllerProvider.overrideWith(() => auth),
      if (refreshAdapter != null)
        refreshDioProvider.overrideWith(
          (ref) => dioWithAdapter(refreshAdapter),
        ),
    ],
  );
  addTearDown(container.dispose);
  // Real dio from the provider (so the real AuthInterceptor is attached), then
  // swap only its transport for the fake adapter.
  final dio = container.read(dioProvider);
  dio.httpClientAdapter = adapter;
  return (container: container, auth: auth, dio: dio, refresh: refreshAdapter);
}

/// Runs [action] and returns the thrown error (not rethrowing), so concurrent
/// failing requests can be awaited together via [Future.wait].
Future<Object?> _capture(Future<Object?> Function() action) async {
  try {
    return await action();
  } catch (e) {
    return e;
  }
}

void main() {
  late FakeSecureStorage storage;

  setUp(() {
    storage = installFakeSecureStorage();
  });

  tearDown(() => storage.reset());

  group('onRequest', () {
    test('attaches Authorization header when a token is stored', () async {
      storage.store['access_token'] = 'tok-123';
      final h = _harness(FakeAdapter()..on('GET', '/ping', json: {'ok': true}));

      await h.dio.get('/ping');

      final sent =
          (h.dio.httpClientAdapter as FakeAdapter).lastRequest.headers;
      expect(sent['Authorization'], 'Bearer tok-123');
    });

    test('omits Authorization header when no token is stored', () async {
      final h = _harness(FakeAdapter()..on('GET', '/ping', json: {'ok': true}));

      await h.dio.get('/ping');

      final sent =
          (h.dio.httpClientAdapter as FakeAdapter).lastRequest.headers;
      expect(sent.containsKey('Authorization'), isFalse);
    });
  });

  group('onError passthrough (no refresh attempted)', () {
    test('passes through non-401 errors unchanged', () async {
      storage.store['access_token'] = 'tok';
      storage.store['refresh_token'] = 'ref';
      final adapter = FakeAdapter()
        ..on('GET', '/data', statusCode: 500, json: {'message': 'boom'});
      final h = _harness(adapter);

      await expectLater(
        h.dio.get('/data'),
        throwsA(
          isA<DioException>().having(
            (e) => e.response?.statusCode,
            'statusCode',
            500,
          ),
        ),
      );
      expect(h.auth.signOutCount, 0);
      // No refresh / no extra retry call.
      expect(adapter.callCount, 1);
    });

    test('passes through 401 on auth-call paths (login/refresh/register)',
        () async {
      storage.store['access_token'] = 'tok';
      storage.store['refresh_token'] = 'ref';
      for (final path in ['/auth/login', '/auth/refresh', '/auth/register']) {
        final adapter = FakeAdapter()
          ..on('POST', path, statusCode: 401, json: {'message': 'no'});
        final h = _harness(adapter);

        await expectLater(
          h.dio.post(path),
          throwsA(isA<DioException>()),
        );
        // Tokens untouched, no sign-out, no second attempt.
        expect(h.auth.signOutCount, 0, reason: path);
        expect(storage.store['access_token'], 'tok', reason: path);
        expect(adapter.callCount, 1, reason: path);
      }
    });

    test('passes through a 401 already marked retried', () async {
      storage.store['access_token'] = 'tok';
      storage.store['refresh_token'] = 'ref';
      final adapter = FakeAdapter()
        ..on('GET', '/data', statusCode: 401, json: {'message': 'no'});
      final h = _harness(adapter);

      await expectLater(
        h.dio.get('/data', options: Options(extra: {'retried': true})),
        throwsA(isA<DioException>()),
      );
      // Marked retried → interceptor must not refresh or sign out.
      expect(h.auth.signOutCount, 0);
      expect(adapter.callCount, 1);
    });
  });

  group('no-refresh-token 401 → fail-safe sign-out', () {
    test('clears tokens and signs out for concurrent 401s', () async {
      // Access token present but NO refresh token → _tryRefresh hits the
      // "treat as signed out" branch (api_client.dart line ~110-114).
      storage.store['access_token'] = 'tok';
      final adapter = FakeAdapter()
        ..on('GET', '/a', statusCode: 401, json: {'message': 'no'})
        ..on('GET', '/b', statusCode: 401, json: {'message': 'no'});
      final h = _harness(adapter);

      // Fire two 401s concurrently; both must be rejected and the session must
      // end (tokens cleared + at least one sign-out).
      final results = await Future.wait([
        _capture(() => h.dio.get('/a')),
        _capture(() => h.dio.get('/b')),
      ]);

      expect(results[0], isA<DioException>());
      expect(results[1], isA<DioException>());
      // Fail-safe guarantees: the user is signed out and tokens are cleared.
      expect(storage.store.containsKey('access_token'), isFalse);
      expect(storage.store.containsKey('refresh_token'), isFalse);

      // Single-flight (fixed in Phase 2.3): `AuthInterceptor` now extends Dio's
      // `QueuedInterceptor`, so `onError` is serialized. The first request's
      // sign-out latches `_signedOut`, and the second queued 401 short-circuits
      // — so `signOutLocally()` fires EXACTLY once across N concurrent 401s
      // (was observed as 2 with the plain `Interceptor` before the fix).
      expect(h.auth.signOutCount, equals(1));
    });

    test('a single no-refresh-token 401 clears tokens and signs out', () async {
      storage.store['access_token'] = 'tok';
      final adapter = FakeAdapter()
        ..on('GET', '/a', statusCode: 401, json: {'message': 'no'});
      final h = _harness(adapter);

      await expectLater(h.dio.get('/a'), throwsA(isA<DioException>()));

      expect(h.auth.signOutCount, 1);
      expect(storage.store.containsKey('access_token'), isFalse);
    });
  });

  group('refresh-and-retry (via refreshDioProvider seam)', () {
    test('happy path: 401 → refresh 200 → retry succeeds with new token',
        () async {
      storage.store['access_token'] = 'old-access';
      storage.store['refresh_token'] = 'good-refresh';

      // First call 401s; the retry (marked `retried`) returns 200.
      var dataCalls = 0;
      final adapter = FakeAdapter()
        ..matcher((options) {
          if (options.path != '/data') return null;
          dataCalls++;
          return options.extra['retried'] == true
              ? const FakeResponse(json: {'ok': true})
              : const FakeResponse(statusCode: 401, json: {'message': 'no'});
        });
      final refreshAdapter = FakeAdapter()
        ..on('POST', '/auth/refresh', json: {
          'accessToken': 'new-access',
          'refreshToken': 'new-refresh',
        });
      final h = _harness(adapter, refreshAdapter: refreshAdapter);

      final response = await h.dio.get('/data');

      expect(response.statusCode, 200);
      expect(response.data, {'ok': true});
      // Refresh fired exactly once; the original request was tried twice.
      expect(refreshAdapter.callCount, 1);
      expect(dataCalls, 2);
      // New tokens persisted.
      expect(storage.store['access_token'], 'new-access');
      expect(storage.store['refresh_token'], 'new-refresh');
      // The retry carried the refreshed bearer token.
      expect(
        adapter.lastRequest.headers['Authorization'],
        'Bearer new-access',
      );
      // Happy path → no sign-out.
      expect(h.auth.signOutCount, 0);
    });

    test('4xx refresh: clears tokens and signs out exactly once', () async {
      storage.store['access_token'] = 'old-access';
      storage.store['refresh_token'] = 'stale-refresh';
      final adapter = FakeAdapter()
        ..on('GET', '/data', statusCode: 401, json: {'message': 'no'});
      final refreshAdapter = FakeAdapter()
        ..on('POST', '/auth/refresh',
            statusCode: 401, json: {'message': 'invalid refresh'});
      final h = _harness(adapter, refreshAdapter: refreshAdapter);

      await expectLater(h.dio.get('/data'), throwsA(isA<DioException>()));

      expect(refreshAdapter.callCount, 1);
      expect(h.auth.signOutCount, 1);
      // 4xx refresh → session over → tokens cleared.
      expect(storage.store.containsKey('access_token'), isFalse);
      expect(storage.store.containsKey('refresh_token'), isFalse);
    });

    test('5xx refresh: KEEPS tokens, no sign-out, original 401 propagates',
        () async {
      storage.store['access_token'] = 'old-access';
      storage.store['refresh_token'] = 'good-refresh';
      final adapter = FakeAdapter()
        ..on('GET', '/data', statusCode: 401, json: {'message': 'no'});
      final refreshAdapter = FakeAdapter()
        ..on('POST', '/auth/refresh',
            statusCode: 503, json: {'message': 'upstream down'});
      final h = _harness(adapter, refreshAdapter: refreshAdapter);

      await expectLater(
        h.dio.get('/data'),
        throwsA(
          isA<DioException>().having(
            (e) => e.response?.statusCode,
            'statusCode',
            401,
          ),
        ),
      );

      expect(refreshAdapter.callCount, 1);
      // FAIL-SAFE: a transient 5xx must NOT discard the session.
      expect(h.auth.signOutCount, 0);
      expect(storage.store['access_token'], 'old-access');
      expect(storage.store['refresh_token'], 'good-refresh');
    });

    test('concurrent dedup: two 401s with a valid refresh → refresh fires once',
        () async {
      storage.store['access_token'] = 'old-access';
      storage.store['refresh_token'] = 'good-refresh';

      // Both protected GETs 401 first, then succeed once retried.
      FakeResponse? protectedRoute(RequestOptions options, String path) {
        if (options.path != path) return null;
        return options.extra['retried'] == true
            ? const FakeResponse(json: {'ok': true})
            : const FakeResponse(statusCode: 401, json: {'message': 'no'});
      }

      final adapter = FakeAdapter()
        ..matcher((o) => protectedRoute(o, '/a'))
        ..matcher((o) => protectedRoute(o, '/b'));
      final refreshAdapter = FakeAdapter()
        ..on('POST', '/auth/refresh', json: {
          'accessToken': 'new-access',
          'refreshToken': 'new-refresh',
        });
      final h = _harness(adapter, refreshAdapter: refreshAdapter);

      final results = await Future.wait([
        _capture(() => h.dio.get('/a')),
        _capture(() => h.dio.get('/b')),
      ]);

      // Both originals resolved (Response, not a thrown DioException).
      expect(results[0], isA<Response<dynamic>>());
      expect(results[1], isA<Response<dynamic>>());
      // QueuedInterceptor serialized onError → the refresh fired exactly once;
      // the second request saw the freshly stored token and retried directly.
      expect(refreshAdapter.callCount, 1);
      expect(h.auth.signOutCount, 0);
      expect(storage.store['access_token'], 'new-access');
    });
  });
}
