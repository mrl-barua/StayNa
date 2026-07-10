import 'dart:convert';
import 'dart:ui';

import 'package:boarding_house/core/theme/app_palettes.dart';
import 'package:boarding_house/features/auth/application/auth_controller.dart';
import 'package:boarding_house/features/auth/domain/auth_user.dart';
import 'package:boarding_house/features/branding/application/branding_providers.dart';
import 'package:boarding_house/features/branding/data/branding_repository.dart';
import 'package:boarding_house/features/branding/domain/brand.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _owner = AuthUser(
  id: 'u1',
  role: UserRole.owner,
  email: 'o@x.com',
  name: 'Owen',
);

/// Deterministic auth state without Dio/secure-storage plumbing: build
/// resolves to a fixed user (or null for signed-out).
class _FakeAuthController extends AuthController {
  _FakeAuthController(this.user);

  final AuthUser? user;

  @override
  Future<AuthUser?> build() async => user;
}

class _FakeBrandingRepository implements BrandingRepository {
  Brand fetchResult = Brand.fallback;
  Object? saveError;
  Brand? savedBrand;
  int saveCalls = 0;

  @override
  Future<Brand> fetchMine() async => fetchResult;

  @override
  Future<Brand> save(Brand brand) async {
    saveCalls++;
    if (saveError != null) throw saveError!;
    savedBrand = brand;
    return brand;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // [fetch] must be configured here (not after the call): the auth future can
  // resolve on the very next event-loop turn, which triggers fetchMine.
  Future<(ProviderContainer, _FakeBrandingRepository)> buildContainer({
    AuthUser? user,
    Brand? fetch,
    Map<String, Object> prefsSeed = const {},
  }) async {
    SharedPreferences.setMockInitialValues(prefsSeed);
    final prefs = await SharedPreferences.getInstance();
    final repo = _FakeBrandingRepository();
    if (fetch != null) repo.fetchResult = fetch;
    final container = ProviderContainer(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        authControllerProvider.overrideWith(() => _FakeAuthController(user)),
        brandingRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    // Mirrors production: the brand is always watched (MaterialApp themes).
    container.listen(brandProvider, (_, __) {});
    return (container, repo);
  }

  String cacheJson(String preset, {String? accent}) =>
      jsonEncode({'preset': preset, 'accent': accent});

  group('BrandController: initial value', () {
    test('signed out with no cache -> fallback brand', () async {
      final (container, _) = await buildContainer();

      expect(container.read(brandProvider), Brand.fallback);

      // Stays fallback after the (null) source resolves.
      await pumpEventQueue();
      expect(container.read(brandProvider), Brand.fallback);
    });

    test('seeds synchronously from the cached brand (flash-free first frame)',
        () async {
      final (container, _) = await buildContainer(
        prefsSeed: {'cached_brand': cacheJson('FOREST', accent: '#112233')},
      );

      final brand = container.read(brandProvider);
      expect(brand.preset, BrandPreset.forest);
      expect(brand.accent, const Color(0xFF112233));
    });

    test('a malformed cache entry falls back instead of throwing', () async {
      final (container, _) = await buildContainer(
        prefsSeed: {'cached_brand': 'not-json'},
      );

      expect(container.read(brandProvider), Brand.fallback);
    });
  });

  group('BrandController: network fold-in', () {
    test('owner network brand replaces the state and rewrites the cache',
        () async {
      const network = Brand(preset: BrandPreset.sunset);
      final (container, _) = await buildContainer(
        user: _owner,
        fetch: network,
        prefsSeed: {'cached_brand': cacheJson('FOREST')},
      );

      // Cache seed first…
      expect(container.read(brandProvider).preset, BrandPreset.forest);

      // …then the resolved network brand wins and is re-cached.
      await pumpEventQueue();
      expect(container.read(brandProvider), network);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cached_brand'), contains('SUNSET'));
    });
  });

  group('BrandController.save', () {
    test('applies optimistically and keeps the server echo', () async {
      const next = Brand(preset: BrandPreset.japanese);
      final (container, repo) = await buildContainer(user: _owner);
      await pumpEventQueue();

      final future =
          container.read(brandProvider.notifier).save(next);
      // Optimistic: visible before the request resolves.
      expect(container.read(brandProvider), next);

      await future;
      expect(container.read(brandProvider), next);
      expect(repo.savedBrand, next);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cached_brand'), contains('JAPANESE'));
    });

    test('reverts state and cache on failure, and rethrows', () async {
      const network = Brand(preset: BrandPreset.forest);
      final (container, repo) =
          await buildContainer(user: _owner, fetch: network);
      await pumpEventQueue();
      expect(container.read(brandProvider), network);

      repo.saveError = Exception('boom');
      await expectLater(
        container
            .read(brandProvider.notifier)
            .save(const Brand(preset: BrandPreset.sunset)),
        throwsA(isA<Exception>()),
      );

      expect(container.read(brandProvider), network);
      expect(repo.saveCalls, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cached_brand'), contains('FOREST'));
    });
  });
}
