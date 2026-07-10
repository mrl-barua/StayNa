import 'package:boarding_house/features/meta/data/meta_repository.dart';
import 'package:boarding_house/features/meta/domain/update_gate.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

void main() {
  group('AppVersionInfo.fromJson', () {
    test('parses the served shape', () {
      final info = AppVersionInfo.fromJson(const {
        'minBuild': 5,
        'latestBuild': 12,
        'url': 'https://stayna.example/download',
      });

      expect(info.minBuild, 5);
      expect(info.latestBuild, 12);
      expect(info.url, 'https://stayna.example/download');
    });

    test('all-null payload (no gate configured) parses to all nulls', () {
      final info = AppVersionInfo.fromJson(const {
        'minBuild': null,
        'latestBuild': null,
        'url': null,
      });

      expect(info.minBuild, isNull);
      expect(info.latestBuild, isNull);
      expect(info.url, isNull);
    });

    test('tolerates missing keys', () {
      final info = AppVersionInfo.fromJson(const {});

      expect(info.minBuild, isNull);
      expect(info.latestBuild, isNull);
      expect(info.url, isNull);
    });

    test('accepts numeric strings, rejects junk and non-positives', () {
      expect(AppVersionInfo.fromJson(const {'minBuild': '7'}).minBuild, 7);
      expect(AppVersionInfo.fromJson(const {'minBuild': 'abc'}).minBuild,
          isNull);
      expect(AppVersionInfo.fromJson(const {'minBuild': 0}).minBuild, isNull);
      expect(AppVersionInfo.fromJson(const {'minBuild': -3}).minBuild, isNull);
      expect(AppVersionInfo.fromJson(const {'minBuild': 3.5}).minBuild,
          isNull);
    });

    test('only http(s) URLs pass; junk degrades to null (button hidden)', () {
      expect(
        AppVersionInfo.fromJson(const {'url': 'http://x.example'}).url,
        'http://x.example',
      );
      expect(
        AppVersionInfo.fromJson(const {'url': 'ftp://x.example'}).url,
        isNull,
      );
      expect(AppVersionInfo.fromJson(const {'url': 'not a url'}).url, isNull);
      expect(AppVersionInfo.fromJson(const {'url': 42}).url, isNull);
    });
  });

  group('decideUpdateGate', () {
    const gate = AppVersionInfo(
      minBuild: 5,
      latestBuild: 12,
      url: 'https://stayna.example/download',
    );

    UpdateGateDecision decide(int? current, {int? lastPrompted}) =>
        decideUpdateGate(
          currentBuild: current,
          info: gate,
          lastPromptedBuild: lastPrompted,
        );

    test('unknown current build never gates (packaging quirk safety)', () {
      expect(decide(null).kind, UpdateGateKind.none);
    });

    test('below minBuild is required, carrying the URL', () {
      final decision = decide(4);
      expect(decision.kind, UpdateGateKind.required);
      expect(decision.url, gate.url);
    });

    test('required wins even when the optional prompt was already shown', () {
      expect(decide(4, lastPrompted: 12).kind, UpdateGateKind.required);
    });

    test('at or above minBuild but below latestBuild is optional', () {
      final decision = decide(5);
      expect(decision.kind, UpdateGateKind.optional);
      expect(decision.latestBuild, 12);
      expect(decision.url, gate.url);
      expect(decide(11).kind, UpdateGateKind.optional);
    });

    test('optional prompt fires once per latestBuild', () {
      expect(decide(11, lastPrompted: 12).kind, UpdateGateKind.none);
      // A previously prompted OLDER latest build does not suppress a new one.
      expect(decide(11, lastPrompted: 10).kind, UpdateGateKind.optional);
    });

    test('at or above latestBuild shows nothing', () {
      expect(decide(12).kind, UpdateGateKind.none);
      expect(decide(99).kind, UpdateGateKind.none);
    });

    test('no gates configured shows nothing regardless of build', () {
      final decision = decideUpdateGate(
        currentBuild: 1,
        info: const AppVersionInfo(),
        lastPromptedBuild: null,
      );
      expect(decision.kind, UpdateGateKind.none);
    });

    test('min-only config gates without an optional prompt', () {
      const info = AppVersionInfo(minBuild: 5);
      expect(
        decideUpdateGate(
          currentBuild: 4,
          info: info,
          lastPromptedBuild: null,
        ).kind,
        UpdateGateKind.required,
      );
      expect(
        decideUpdateGate(
          currentBuild: 5,
          info: info,
          lastPromptedBuild: null,
        ).kind,
        UpdateGateKind.none,
      );
    });
  });

  group('MetaRepository.fetchAppVersion', () {
    test('GETs /meta/app-version and parses the payload', () async {
      final adapter = FakeAdapter();
      adapter.on('GET', '/meta/app-version', json: {
        'minBuild': 2,
        'latestBuild': 3,
        'url': 'https://stayna.example/apk',
      });
      final repo = MetaRepository(dioWithAdapter(adapter));

      final info = await repo.fetchAppVersion();

      expect(adapter.lastRequest.method, 'GET');
      expect(adapter.lastRequest.path, '/meta/app-version');
      expect(info.minBuild, 2);
      expect(info.latestBuild, 3);
      expect(info.url, 'https://stayna.example/apk');
    });

    test('a non-map payload degrades to the all-null info', () async {
      final adapter = FakeAdapter();
      adapter.on('GET', '/meta/app-version', json: ['weird']);
      final repo = MetaRepository(dioWithAdapter(adapter));

      final info = await repo.fetchAppVersion();

      expect(info.minBuild, isNull);
      expect(info.latestBuild, isNull);
      expect(info.url, isNull);
    });
  });
}
