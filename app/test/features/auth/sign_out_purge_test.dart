import 'dart:typed_data';

import 'package:boarding_house/core/api/api_client.dart';
import 'package:boarding_house/core/widgets/auth_image.dart';
import 'package:boarding_house/features/auth/application/auth_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/fake_secure_storage.dart';

void main() {
  late FakeSecureStorage storage;

  setUp(() {
    storage = installFakeSecureStorage();
    storage.store['access_token'] = 'tok';
    storage.store['refresh_token'] = 'ref';
  });

  tearDown(() => storage.reset());

  /// Container with a real Dio (fake adapter), real TokenStore + AuthController
  /// and the real AuthRepository (logout hits the fake adapter, not the wire).
  ProviderContainer buildContainer(FakeAdapter adapter) {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(dioProvider).httpClientAdapter = adapter;
    return container;
  }

  test('authImageBytesProvider is autoDispose (freed when unwatched)', () async {
    final adapter = FakeAdapter()
      ..on('GET', '/files/proofs/a.jpg', body: 'IMG1');
    final container = buildContainer(adapter);

    // The compile-time type is the proof the provider is autoDispose: a plain
    // FutureProvider.family would not satisfy this cast.
    expect(
      authImageBytesProvider('proofs/a.jpg'),
      isA<AutoDisposeFutureProvider<Uint8List>>(),
    );

    // No retained listener → the element auto-disposes after each read, so a
    // second read re-fetches over the network (callCount climbs to 2) instead
    // of serving session-cached bytes.
    await container.read(authImageBytesProvider('proofs/a.jpg').future);
    expect(adapter.callCount, 1);

    await container.read(authImageBytesProvider('proofs/a.jpg').future);
    expect(adapter.callCount, 2,
        reason: 'autoDispose should drop the cached bytes when unwatched');
  });

  test('logout() purges cached image bytes (no stale bytes survive)', () async {
    final adapter = FakeAdapter()
      ..on('GET', '/files/proofs/a.jpg', body: 'USER1-BYTES')
      ..on('POST', '/auth/logout', statusCode: 204, body: '');
    final container = buildContainer(adapter);

    int fileFetches() =>
        adapter.requests.where((r) => r.path.startsWith('/files/')).length;

    // Keep the image alive across logout (simulating an on-screen proof).
    final sub = container.listen(
      authImageBytesProvider('proofs/a.jpg'),
      (_, __) {},
    );
    final first =
        await container.read(authImageBytesProvider('proofs/a.jpg').future);
    expect(String.fromCharCodes(first), 'USER1-BYTES');
    expect(fileFetches(), 1);

    await container.read(authControllerProvider.notifier).logout();

    // After logout the previous bytes must no longer be served from cache: the
    // next read re-fetches the image (not just the logout POST bumping counts).
    final after =
        await container.read(authImageBytesProvider('proofs/a.jpg').future);
    expect(fileFetches(), 2,
        reason: 'logout must invalidate cached image bytes');
    expect(String.fromCharCodes(after), 'USER1-BYTES');
    sub.close();
  });

  test('signOutLocally() purges cached image bytes', () async {
    final adapter = FakeAdapter()
      ..on('GET', '/files/proofs/a.jpg', body: 'USER1-BYTES');
    final container = buildContainer(adapter);

    final sub = container.listen(
      authImageBytesProvider('proofs/a.jpg'),
      (_, __) {},
    );
    await container.read(authImageBytesProvider('proofs/a.jpg').future);
    expect(adapter.callCount, 1);

    container.read(authControllerProvider.notifier).signOutLocally();

    await container.read(authImageBytesProvider('proofs/a.jpg').future);
    expect(adapter.callCount, greaterThan(1),
        reason: 'signOutLocally must invalidate cached image bytes');
    sub.close();
  });
}
