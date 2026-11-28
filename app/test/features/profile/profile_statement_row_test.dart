import 'package:boarding_house/core/utils/package_info.dart';
import 'package:boarding_house/features/auth/application/auth_controller.dart';
import 'package:boarding_house/features/auth/domain/auth_user.dart';
import 'package:boarding_house/features/my_room/application/my_room_providers.dart';
import 'package:boarding_house/features/my_room/domain/models.dart';
import 'package:boarding_house/features/notifications/application/notifications_providers.dart';
import 'package:boarding_house/features/profile/presentation/profile_screen.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../helpers/test_theme.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this.user);

  final AuthUser user;

  @override
  Future<AuthUser?> build() async => user;
}

MyRoom _room() => MyRoom(
      id: 'tenancy-1',
      monthlyRent: 3000,
      dueDay: 5,
      moveIn: DateTime(2026),
      depositHeld: 0,
      advanceHeld: 0,
      roomName: 'Room 2',
      houseName: 'House',
      houseAddress: 'Address',
      capacity: 2,
      occupied: 1,
      items: const [],
      orderingEnabled: false,
    );

void main() {
  Future<void> pump(
    WidgetTester tester,
    UserRole role,
    MyRoom? room, {
    Locale? locale,
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(
              AuthUser(id: 'u', role: role, email: 'a@b.c', name: 'Sample User'),
            ),
          ),
          myRoomProvider.overrideWith((ref) async => room),
          unreadCountProvider.overrideWith((ref) async => 0),
          packageInfoProvider.overrideWith(
            (ref) async => PackageInfo(
              appName: 'boarding_house',
              packageName: 'app.stayna',
              version: '1.0.0',
              buildNumber: '1',
            ),
          ),
        ],
        child: MaterialApp(
          theme: theme ?? testLightTheme(),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  const statement = 'Statement of account';

  testWidgets('tenant with a tenancy sees the statement rows', (tester) async {
    await pump(tester, UserRole.tenant, _room());
    expect(find.text(statement), findsOneWidget);
    expect(find.text('Download statement (PDF)'), findsOneWidget);
  });

  testWidgets('tenant without a tenancy does not', (tester) async {
    await pump(tester, UserRole.tenant, null);
    expect(find.text(statement), findsNothing);
  });

  testWidgets('owner does not, and About shows the product name',
      (tester) async {
    await pump(tester, UserRole.owner, _room());
    expect(find.text(statement), findsNothing);
    await tester.scrollUntilVisible(find.text('About'), 200);
    expect(find.textContaining('boarding_house'), findsNothing);
    expect(find.text('StayNa 1.0.0 (1)'), findsOneWidget);
  });

  testWidgets('fits a narrow phone in Filipino and dark', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(
      tester,
      UserRole.owner,
      null,
      locale: const Locale('fil'),
      theme: testDarkTheme(),
    );
    expect(tester.takeException(), isNull);
  });
}
