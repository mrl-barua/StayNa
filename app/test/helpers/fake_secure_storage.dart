import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Installs an in-memory handler for the `flutter_secure_storage` MethodChannel
/// so a REAL `FlutterSecureStorage`/`TokenStore` exercises its actual
/// read/write/delete path against a [Map] instead of platform keystore.
///
/// Call [TestWidgetsFlutterBinding.ensureInitialized] before this (or just call
/// [installFakeSecureStorage] which does it for you). The returned [Map] is the
/// live backing store — assert on it directly. Tear down with [reset].
class FakeSecureStorage {
  final Map<String, String> store = {};

  static const _channel =
      MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, _handle);
  }

  void reset() {
    store.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  }

  Future<Object?> _handle(MethodCall call) async {
    final args = (call.arguments as Map?) ?? const {};
    final key = args['key'] as String?;
    switch (call.method) {
      case 'read':
        return store[key];
      case 'write':
        store[key!] = args['value'] as String;
        return null;
      case 'delete':
        store.remove(key);
        return null;
      case 'readAll':
        return Map<String, String>.from(store);
      case 'deleteAll':
        store.clear();
        return null;
      case 'containsKey':
        return store.containsKey(key);
      default:
        return null;
    }
  }
}

/// Convenience: ensure the binding, install the handler, and seed initial
/// values. Returns the [FakeSecureStorage] — register `addTearDown(fake.reset)`.
FakeSecureStorage installFakeSecureStorage({Map<String, String>? seed}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fake = FakeSecureStorage();
  fake.install();
  if (seed != null) fake.store.addAll(seed);
  return fake;
}
