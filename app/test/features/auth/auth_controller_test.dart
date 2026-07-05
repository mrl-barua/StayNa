import 'package:boarding_house/core/api/api_client.dart';
import 'package:boarding_house/features/auth/application/auth_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/fake_secure_storage.dart';

/// Cold-start session restore: a transient failure must keep the session
/// (error state + tokens intact) so /splash can retry, while a genuine 401
/// resolves to signed-out with tokens cleared.
void main() {
  late FakeSecureStorage storage;

  setUp(() {
    storage = installFakeSecureStorage();
    storage.store['access_token'] = 'tok';
    storage.store['refresh_token'] = 'ref';
  });

  tearDown(() => storage.reset());

  /// Container whose api Dio AND `/auth/refresh` transport both use [adapter],
  /// so nothing touches the real network (same pattern as the interceptor
  /// tests).
  ProviderContainer buildContainer(FakeAdapter adapter) {
    final container = ProviderContainer(
      overrides: [
        refreshDioProvider.overrideWith((ref) => dioWithAdapter(adapter)),
      ],
    );
    addTearDown(container.dispose);
    container.read(dioProvider).httpClientAdapter = adapter;
    return container;
  }

  Map<String, dynamic> me() => {
        'id': 'u1',
        'role': 'OWNER',
        'email': 'owner@example.com',
        'name': 'Owen Owner',
      };

  test('transient restore failure (500) -> error state, tokens survive',
      () async {
    final adapter = FakeAdapter()
      ..on('GET', '/auth/me', statusCode: 500, json: {'message': 'boom'});
    final container = buildContainer(adapter);

    await expectLater(
      container.read(authControllerProvider.future),
      throwsA(isA<DioException>()),
    );

    expect(container.read(authControllerProvider).hasError, isTrue);
    // The session must survive so a retry (or next launch) can still restore.
    expect(storage.store['access_token'], 'tok');
    expect(storage.store['refresh_token'], 'ref');
  });

  test('retryRestore() after a transient failure recovers the signed-in user',
      () async {
    var meCalls = 0;
    final adapter = FakeAdapter()
      ..matcher((options) {
        if (options.path != '/auth/me') return null;
        meCalls++;
        return meCalls == 1
            ? const FakeResponse(statusCode: 500, json: {'message': 'boom'})
            : FakeResponse(json: me());
      });
    final container = buildContainer(adapter);

    await expectLater(
      container.read(authControllerProvider.future),
      throwsA(isA<DioException>()),
    );

    await container.read(authControllerProvider.notifier).retryRestore();

    final state = container.read(authControllerProvider);
    expect(state.hasError, isFalse);
    expect(state.valueOrNull?.id, 'u1');
    expect(meCalls, 2);
  });

  test('retryRestore() that fails again stays in the error state', () async {
    final adapter = FakeAdapter()
      ..on('GET', '/auth/me', statusCode: 500, json: {'message': 'boom'});
    final container = buildContainer(adapter);

    await expectLater(
      container.read(authControllerProvider.future),
      throwsA(isA<DioException>()),
    );

    await container.read(authControllerProvider.notifier).retryRestore();

    expect(container.read(authControllerProvider).hasError, isTrue);
    expect(storage.store['access_token'], 'tok');
  });

  test('genuine 401 (refresh also rejected) -> signed out, tokens cleared',
      () async {
    final adapter = FakeAdapter()
      ..on('GET', '/auth/me', statusCode: 401, json: {'message': 'nope'})
      ..on('POST', '/auth/refresh', statusCode: 401, json: {'message': 'no'});
    final container = buildContainer(adapter);

    final user = await container.read(authControllerProvider.future);

    expect(user, isNull);
    expect(container.read(authControllerProvider).hasError, isFalse);
    expect(storage.store.containsKey('access_token'), isFalse);
    expect(storage.store.containsKey('refresh_token'), isFalse);
  });
}
