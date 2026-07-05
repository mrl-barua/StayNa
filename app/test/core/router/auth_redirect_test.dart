import 'package:boarding_house/core/router/app_router.dart';
import 'package:boarding_house/features/auth/domain/auth_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _owner = AuthUser(
  id: 'u1',
  role: UserRole.owner,
  email: 'o@x.com',
  name: 'Owen',
);
const _tenant = AuthUser(
  id: 'u2',
  role: UserRole.tenant,
  email: 't@x.com',
  name: 'Tina',
);

const _loading = AsyncLoading<AuthUser?>();
final _restoreFailed =
    AsyncError<AuthUser?>(Exception('offline'), StackTrace.empty);
const _signedOut = AsyncData<AuthUser?>(null);
const _ownerIn = AsyncData<AuthUser?>(_owner);
const _tenantIn = AsyncData<AuthUser?>(_tenant);

String? _go(AsyncValue<AuthUser?> auth, String location) =>
    authRedirect(auth: auth, location: location);

void main() {
  group('authRedirect: restore in flight (loading)', () {
    test('holds /splash and auth screens, funnels everything else to /splash',
        () {
      expect(_go(_loading, '/splash'), isNull);
      expect(_go(_loading, '/login'), isNull);
      expect(_go(_loading, '/register'), isNull);
      expect(_go(_loading, '/forgot-password'), isNull);
      expect(_go(_loading, '/t/home'), '/splash');
      expect(_go(_loading, '/o/dashboard'), '/splash');
    });
  });

  group('authRedirect: restore failed transiently (error)', () {
    test('stays on /splash — NOT signed out, tokens may still be valid', () {
      expect(_go(_restoreFailed, '/splash'), isNull);
    });

    test('deep locations funnel back to /splash, not /login', () {
      expect(_go(_restoreFailed, '/t/home'), '/splash');
      expect(_go(_restoreFailed, '/o/dashboard'), '/splash');
      expect(_go(_restoreFailed, '/notifications'), '/splash');
    });

    test('auth screens keep their inline error (failed login attempt)', () {
      expect(_go(_restoreFailed, '/login'), isNull);
      expect(_go(_restoreFailed, '/register'), isNull);
      expect(_go(_restoreFailed, '/forgot-password'), isNull);
    });
  });

  group('authRedirect: signed out (data null — includes 401 during restore)',
      () {
    test('lands on /login from anywhere except auth screens', () {
      expect(_go(_signedOut, '/splash'), '/login');
      expect(_go(_signedOut, '/t/home'), '/login');
      expect(_go(_signedOut, '/profile/change-password'), '/login');
      expect(_go(_signedOut, '/login'), isNull);
      expect(_go(_signedOut, '/register'), isNull);
    });

    test('allows /forgot-password while signed out', () {
      expect(_go(_signedOut, '/forgot-password'), isNull);
    });
  });

  group('authRedirect: signed in', () {
    test('successful restore/retry routes to the correct role shell', () {
      expect(_go(_ownerIn, '/splash'), '/o/dashboard');
      expect(_go(_tenantIn, '/splash'), '/t/home');
    });

    test('auth screens bounce to the role home', () {
      expect(_go(_ownerIn, '/login'), '/o/dashboard');
      expect(_go(_tenantIn, '/forgot-password'), '/t/home');
    });

    test('cross-role locations bounce home; own routes stay', () {
      expect(_go(_ownerIn, '/t/home'), '/o/dashboard');
      expect(_go(_tenantIn, '/o/rooms'), '/t/home');
      expect(_go(_ownerIn, '/o/payments'), isNull);
      expect(_go(_tenantIn, '/t/bills'), isNull);
      expect(_go(_ownerIn, '/profile/change-password'), isNull);
      expect(_go(_tenantIn, '/profile/change-password'), isNull);
    });
  });
}
