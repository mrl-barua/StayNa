import 'package:boarding_house/core/api/api_client.dart';
import 'package:boarding_house/features/auth/data/auth_repository.dart';
import 'package:boarding_house/features/auth/domain/auth_user.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/fake_secure_storage.dart';

Map<String, dynamic> _session({
  String access = 'access-1',
  String refresh = 'refresh-1',
  Map<String, dynamic>? user,
}) =>
    {
      'accessToken': access,
      'refreshToken': refresh,
      'user': user ??
          {
            'id': 'u1',
            'role': 'OWNER',
            'email': 'owner@example.com',
            'name': 'Owen Owner',
            'phone': '0917',
          },
    };

void main() {
  late FakeSecureStorage storage;
  late FakeAdapter adapter;
  late TokenStore tokens;
  late AuthRepository repo;

  setUp(() {
    storage = installFakeSecureStorage();
    // Real TokenStore + real FlutterSecureStorage, driven through the mocked
    // MethodChannel — exercises the actual persistence path.
    tokens = TokenStore(const FlutterSecureStorage());
    adapter = FakeAdapter();
    repo = AuthRepository(dioWithAdapter(adapter), tokens);
  });

  tearDown(() => storage.reset());

  group('login', () {
    test('persists access + refresh tokens and returns parsed user', () async {
      adapter.on('POST', '/auth/login', json: _session());

      final user = await repo.login(
        email: 'owner@example.com',
        password: 'secret',
      );

      expect(user, isA<AuthUser>());
      expect(user.id, 'u1');
      expect(user.role, UserRole.owner);
      expect(user.email, 'owner@example.com');
      expect(await tokens.accessToken, 'access-1');
      expect(await tokens.refreshToken, 'refresh-1');
      // Sent the credentials we were given.
      expect(adapter.lastRequest.path, '/auth/login');
      expect(
        (adapter.lastRequest.body as Map)['email'],
        'owner@example.com',
      );
    });
  });

  group('login: mustChangePassword flag', () {
    test('defaults to false when the key is absent (backend not landed yet)',
        () async {
      adapter.on('POST', '/auth/login', json: _session());

      final user = await repo.login(email: 'o@x.com', password: 'pw');

      expect(user.mustChangePassword, isFalse);
    });

    test('reads `mustChangePassword: true` from the login user payload',
        () async {
      adapter.on(
        'POST',
        '/auth/login',
        json: _session(user: {
          'id': 'u1',
          'role': 'OWNER',
          'email': 'owner@example.com',
          'name': 'Owen Owner',
          'mustChangePassword': true,
        }),
      );

      final user = await repo.login(email: 'o@x.com', password: 'pw');

      expect(user.mustChangePassword, isTrue);
    });

    test('tolerates a non-boolean value (treated as false)', () async {
      adapter.on(
        'POST',
        '/auth/login',
        json: _session(user: {
          'id': 'u1',
          'role': 'OWNER',
          'email': 'owner@example.com',
          'name': 'Owen Owner',
          'mustChangePassword': null,
        }),
      );

      final user = await repo.login(email: 'o@x.com', password: 'pw');

      expect(user.mustChangePassword, isFalse);
    });
  });

  group('login: emailVerified flag', () {
    test('defaults to TRUE when the key is absent (legacy payloads never nag)',
        () async {
      adapter.on('POST', '/auth/login', json: _session());

      final user = await repo.login(email: 'o@x.com', password: 'pw');

      expect(user.emailVerified, isTrue);
    });

    test('reads `emailVerified: false` from the login user payload', () async {
      adapter.on(
        'POST',
        '/auth/login',
        json: _session(user: {
          'id': 'u1',
          'role': 'OWNER',
          'email': 'owner@example.com',
          'name': 'Owen Owner',
          'emailVerified': false,
        }),
      );

      final user = await repo.login(email: 'o@x.com', password: 'pw');

      expect(user.emailVerified, isFalse);
    });

    test('reads `emailVerified: true`', () async {
      adapter.on(
        'POST',
        '/auth/login',
        json: _session(user: {
          'id': 'u1',
          'role': 'OWNER',
          'email': 'owner@example.com',
          'name': 'Owen Owner',
          'emailVerified': true,
        }),
      );

      final user = await repo.login(email: 'o@x.com', password: 'pw');

      expect(user.emailVerified, isTrue);
    });

    test('tolerates a non-boolean value (treated as verified — no nag)',
        () async {
      adapter.on(
        'POST',
        '/auth/login',
        json: _session(user: {
          'id': 'u1',
          'role': 'OWNER',
          'email': 'owner@example.com',
          'name': 'Owen Owner',
          'emailVerified': null,
        }),
      );

      final user = await repo.login(email: 'o@x.com', password: 'pw');

      expect(user.emailVerified, isTrue);
    });
  });

  group('register', () {
    test('includes phone when non-empty', () async {
      adapter.on('POST', '/auth/register', json: _session());

      await repo.register(
        inviteCode: 'INV',
        email: 'a@b.com',
        password: 'pw',
        name: 'Ann',
        phone: '0917',
      );

      final body = adapter.lastRequest.body as Map;
      expect(body.containsKey('phone'), isTrue);
      expect(body['phone'], '0917');
      expect(body['inviteCode'], 'INV');
    });

    test('omits phone when null', () async {
      adapter.on('POST', '/auth/register', json: _session());

      await repo.register(
        inviteCode: 'INV',
        email: 'a@b.com',
        password: 'pw',
        name: 'Ann',
      );

      expect((adapter.lastRequest.body as Map).containsKey('phone'), isFalse);
    });

    test('omits phone when empty string', () async {
      adapter.on('POST', '/auth/register', json: _session());

      await repo.register(
        inviteCode: 'INV',
        email: 'a@b.com',
        password: 'pw',
        name: 'Ann',
        phone: '',
      );

      expect((adapter.lastRequest.body as Map).containsKey('phone'), isFalse);
    });
  });

  group('restoreSession', () {
    test('returns null when no tokens stored (skips /auth/me)', () async {
      final user = await repo.restoreSession();

      expect(user, isNull);
      // No network call should have been made.
      expect(adapter.callCount, 0);
    });

    test('returns the user from /auth/me when a token is stored', () async {
      await tokens.save(access: 'a', refresh: 'r');
      adapter.on('GET', '/auth/me', json: {
        'id': 'u9',
        'role': 'TENANT',
        'email': 't@x.com',
        'name': 'Tina',
      });

      final user = await repo.restoreSession();

      expect(user, isNotNull);
      expect(user!.id, 'u9');
      expect(user.role, UserRole.tenant);
      expect(adapter.lastRequest.path, '/auth/me');
    });

    test('on 401 clears tokens and returns null', () async {
      await tokens.save(access: 'a', refresh: 'r');
      adapter.on('GET', '/auth/me', statusCode: 401, json: {'message': 'nope'});

      final user = await repo.restoreSession();

      expect(user, isNull);
      expect(await tokens.accessToken, isNull);
      expect(await tokens.refreshToken, isNull);
    });

    test('rethrows non-401 errors (e.g. 500) and keeps tokens', () async {
      await tokens.save(access: 'a', refresh: 'r');
      adapter.on('GET', '/auth/me', statusCode: 500, json: {'message': 'boom'});

      await expectLater(repo.restoreSession(), throwsA(isA<DioException>()));
      // Tokens must survive a transient server error.
      expect(await tokens.accessToken, 'a');
    });
  });

  group('changePassword', () {
    test('posts current+new password and persists the fresh token pair',
        () async {
      await tokens.save(access: 'old-a', refresh: 'old-r');
      adapter.on(
        'POST',
        '/auth/change-password',
        json: _session(access: 'access-2', refresh: 'refresh-2'),
      );

      final user = await repo.changePassword(
        currentPassword: 'old-secret',
        newPassword: 'new-secret-123',
      );

      expect(adapter.lastRequest.path, '/auth/change-password');
      final body = adapter.lastRequest.body as Map;
      expect(body['currentPassword'], 'old-secret');
      expect(body['newPassword'], 'new-secret-123');
      // The device must stay signed in on the NEW pair (login-shaped reply).
      expect(await tokens.accessToken, 'access-2');
      expect(await tokens.refreshToken, 'refresh-2');
      expect(user.id, 'u1');
    });

    test('on 400 (wrong current password) throws and keeps existing tokens',
        () async {
      await tokens.save(access: 'old-a', refresh: 'old-r');
      adapter.on(
        'POST',
        '/auth/change-password',
        statusCode: 400,
        json: {'message': 'Current password is incorrect'},
      );

      await expectLater(
        repo.changePassword(currentPassword: 'wrong', newPassword: 'n' * 8),
        throwsA(isA<DioException>()),
      );
      expect(await tokens.accessToken, 'old-a');
      expect(await tokens.refreshToken, 'old-r');
    });
  });

  group('forgotPassword', () {
    test('posts the email', () async {
      adapter.on('POST', '/auth/forgot-password', json: {});

      await repo.forgotPassword(email: 'a@b.com');

      expect(adapter.lastRequest.path, '/auth/forgot-password');
      expect(adapter.lastRequest.body, {'email': 'a@b.com'});
    });
  });

  group('resetPassword', () {
    test('posts email, code and new password', () async {
      adapter.on('POST', '/auth/reset-password', json: {});

      await repo.resetPassword(
        email: 'a@b.com',
        code: '123456',
        newPassword: 'new-secret-123',
      );

      expect(adapter.lastRequest.path, '/auth/reset-password');
      expect(adapter.lastRequest.body, {
        'email': 'a@b.com',
        'code': '123456',
        'newPassword': 'new-secret-123',
      });
    });

    test('on 400 (invalid code) rethrows for the UI to surface', () async {
      adapter.on(
        'POST',
        '/auth/reset-password',
        statusCode: 400,
        json: {'message': 'Invalid or expired code'},
      );

      await expectLater(
        repo.resetPassword(
          email: 'a@b.com',
          code: '000000',
          newPassword: 'new-secret-123',
        ),
        throwsA(isA<DioException>()),
      );
    });
  });

  group('verifyEmail', () {
    test('posts email and code', () async {
      adapter.on('POST', '/auth/verify-email', json: {});

      await repo.verifyEmail(email: 'a@b.com', code: '123456');

      expect(adapter.lastRequest.path, '/auth/verify-email');
      expect(adapter.lastRequest.body, {'email': 'a@b.com', 'code': '123456'});
    });

    test('on 400 (invalid code) rethrows for the UI to surface', () async {
      adapter.on(
        'POST',
        '/auth/verify-email',
        statusCode: 400,
        json: {'message': 'Invalid or expired code'},
      );

      await expectLater(
        repo.verifyEmail(email: 'a@b.com', code: '000000'),
        throwsA(isA<DioException>()),
      );
    });
  });

  group('resendVerification', () {
    test('posts the email', () async {
      adapter.on('POST', '/auth/resend-verification', json: {});

      await repo.resendVerification(email: 'a@b.com');

      expect(adapter.lastRequest.path, '/auth/resend-verification');
      expect(adapter.lastRequest.body, {'email': 'a@b.com'});
    });
  });

  group('changeEmail', () {
    test('posts newEmail+password and returns the flat user summary',
        () async {
      adapter.on('POST', '/auth/change-email', json: {
        'id': 'u1',
        'role': 'TENANT',
        'email': 'right@x.com',
        'name': 'Tina',
        'emailVerified': false,
      });

      final user = await repo.changeEmail(
        newEmail: 'right@x.com',
        password: 'pw',
      );

      expect(adapter.lastRequest.path, '/auth/change-email');
      expect(adapter.lastRequest.body, {
        'newEmail': 'right@x.com',
        'password': 'pw',
      });
      expect(user.email, 'right@x.com');
      expect(user.emailVerified, isFalse);
    });

    test('on 409 (already verified / email taken) rethrows', () async {
      adapter.on(
        'POST',
        '/auth/change-email',
        statusCode: 409,
        json: {'message': 'That email address is already in use'},
      );

      await expectLater(
        repo.changeEmail(newEmail: 'taken@x.com', password: 'pw'),
        throwsA(isA<DioException>()),
      );
    });
  });

  group('deleteAccount', () {
    test('sends DELETE /auth/account with the password and wipes tokens on 204',
        () async {
      await tokens.save(access: 'a', refresh: 'r');
      adapter.on('DELETE', '/auth/account', statusCode: 204, body: '');

      await repo.deleteAccount(password: 'secret');

      expect(adapter.lastRequest.method, 'DELETE');
      expect(adapter.lastRequest.path, '/auth/account');
      expect(adapter.lastRequest.body, {'password': 'secret'});
      expect(await tokens.accessToken, isNull);
      expect(await tokens.refreshToken, isNull);
    });

    test('on 400 (wrong password) rethrows and keeps the session', () async {
      await tokens.save(access: 'a', refresh: 'r');
      adapter.on(
        'DELETE',
        '/auth/account',
        statusCode: 400,
        json: {'message': 'Password is incorrect'},
      );

      await expectLater(
        repo.deleteAccount(password: 'wrong'),
        throwsA(isA<DioException>()),
      );
      expect(await tokens.accessToken, 'a');
      expect(await tokens.refreshToken, 'r');
    });

    test('on 409 (move-out preconditions) rethrows and keeps the session',
        () async {
      await tokens.save(access: 'a', refresh: 'r');
      adapter.on(
        'DELETE',
        '/auth/account',
        statusCode: 409,
        json: {
          'message':
              'You still have an active tenancy. Ask your owner to move you '
                  'out first.',
        },
      );

      await expectLater(
        repo.deleteAccount(password: 'secret'),
        throwsA(isA<DioException>()),
      );
      expect(await tokens.accessToken, 'a');
    });
  });

  group('logout', () {
    test('clears tokens even when the network POST throws', () async {
      await tokens.save(access: 'a', refresh: 'r');
      // No route registered for /auth/logout → adapter throws (network failure).

      await repo.logout();

      expect(await tokens.accessToken, isNull);
      expect(await tokens.refreshToken, isNull);
    });

    test('clears tokens on a successful logout', () async {
      await tokens.save(access: 'a', refresh: 'r');
      adapter.on('POST', '/auth/logout', statusCode: 204, body: '');

      await repo.logout();

      expect(await tokens.accessToken, isNull);
      expect(await tokens.refreshToken, isNull);
    });

    test('background server logout carries the pre-wipe access token',
        () async {
      await tokens.save(access: 'a', refresh: 'r');
      adapter.on('POST', '/auth/logout', statusCode: 204, body: '');

      // logout() returns as soon as local state is wiped; the POST is
      // fire-and-forget, so give the event loop a beat to deliver it.
      await repo.logout();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final posts =
          adapter.requests.where((r) => r.path == '/auth/logout').toList();
      expect(posts, hasLength(1),
          reason: 'server-side revocation still fires after the local wipe');
      expect(posts.single.headers['Authorization'], 'Bearer a',
          reason: 'the call must authenticate with the captured token');
    });
  });
}
