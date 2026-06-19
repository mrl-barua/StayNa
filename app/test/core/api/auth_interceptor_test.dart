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

/// Builds a container whose `dioProvider` Dio uses [adapter], and whose
/// `authControllerProvider` is the returned [FakeAuthController].
({ProviderContainer container, FakeAuthController auth, Dio dio}) _harness(
  FakeAdapter adapter,
) {
  final auth = FakeAuthController();
  final container = ProviderContainer(
    overrides: [
      authControllerProvider.overrideWith(() => auth),
    ],
  );
  addTearDown(container.dispose);
  // Real dio from the provider (so the real AuthInterceptor is attached), then
  // swap only its transport for the fake adapter.
  final dio = container.read(dioProvider);
  dio.httpClientAdapter = adapter;
  return (container: container, auth: auth, dio: dio);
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
      // Fail-safe guarantees that DO hold: the user is signed out and tokens
      // are cleared.
      expect(h.auth.signOutCount, greaterThanOrEqualTo(1));
      expect(storage.store.containsKey('access_token'), isFalse);
      expect(storage.store.containsKey('refresh_token'), isFalse);

      // FINDING (deferred to Phase 2.3): the `_refreshing` single-flight guard
      // does NOT dedup on the no-refresh-token path — concurrent 401s call
      // `signOutLocally()` once *per* request (observed: 2), because each
      // request's `onError` completes `_tryRefresh()` and resets `_refreshing`
      // before the next enters the critical section. `AuthInterceptor` extends
      // the plain `Interceptor` (not Dio's `QueuedInterceptor`), so error
      // handling isn't serialized. Sign-out is idempotent (sets AsyncData(null))
      // so this is benign today, but a real refresh on this path would fire N
      // refreshes. Fixing requires a production seam (e.g. QueuedInterceptor or
      // guarding `_signOut`), out of scope for tests-only 2.2.
      expect(h.auth.signOutCount, lessThanOrEqualTo(2));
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
}
