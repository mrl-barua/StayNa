import 'package:boarding_house/core/utils/cursor_page.dart';
import 'package:boarding_house/features/auth/application/auth_controller.dart';
import 'package:boarding_house/features/auth/domain/auth_user.dart';
import 'package:boarding_house/features/notifications/application/notifications_providers.dart';
import 'package:boarding_house/features/notifications/data/notifications_repository.dart';
import 'package:boarding_house/features/notifications/domain/models.dart';
import 'package:boarding_house/features/notifications/presentation/notification_lifecycle.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _owner = AuthUser(
  id: 'u1',
  role: UserRole.owner,
  email: 'o@x.com',
  name: 'Owen',
);

/// Deterministic auth state; [setUser] flips it mid-test to exercise the
/// sign-in/out transitions the refresher listens for.
class _FakeAuthController extends AuthController {
  _FakeAuthController(this.initial);

  final AuthUser? initial;

  @override
  Future<AuthUser?> build() async => initial;

  void setUser(AuthUser? user) => state = AsyncData(user);
}

/// Counts fetches so provider invalidations become observable.
class _FakeNotificationsRepository implements NotificationsRepository {
  int listCalls = 0;
  int unreadCalls = 0;

  @override
  Future<CursorPage<AppNotification>> list({String? cursor, int? limit}) async {
    listCalls++;
    return const CursorPage(items: []);
  }

  @override
  Future<int> unreadCount() async {
    unreadCalls++;
    return 0;
  }

  @override
  Future<void> markRead(String id) async {}

  @override
  Future<void> markAllRead() async {}

  @override
  Future<void> dismiss(String id) async {}
}

void main() {
  late _FakeNotificationsRepository repo;
  late _FakeAuthController auth;

  /// Pumps the refresher with live listeners on both providers. Each provider
  /// builds once when listened (1 fetch each); when [user] is signed in, the
  /// restore resolving null->user also fires the refresher's sign-in refresh,
  /// so the signed-in baseline is 2 fetches each.
  Future<void> pumpRefresher(WidgetTester tester, {AuthUser? user}) async {
    repo = _FakeNotificationsRepository();
    auth = _FakeAuthController(user);
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(() => auth),
        notificationsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    // Keep the autoDispose providers alive, as the bell/Alerts tab would.
    container.listen(notificationsProvider, (_, __) {});
    container.listen(unreadCountProvider, (_, __) {});
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const NotificationLifecycleRefresher(child: SizedBox.shrink()),
      ),
    );
    await tester.pump(); // auth restore + initial provider fetches
  }

  /// Unmounts the refresher so its poll timer is cancelled before the
  /// pending-timer check at the end of the test.
  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox.shrink());

  testWidgets('resume refreshes the badge and the list while signed in',
      (tester) async {
    await pumpRefresher(tester, user: _owner);
    expect(repo.unreadCalls, 2); // initial build + sign-in refresh
    expect(repo.listCalls, 2);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(repo.unreadCalls, 3);
    expect(repo.listCalls, 3);
    await unmount(tester);
  });

  testWidgets('signed out: resume and the poll cadence fetch nothing',
      (tester) async {
    await pumpRefresher(tester);
    // Baseline is the providers' own initial build, not the refresher.
    expect(repo.unreadCalls, 1);
    expect(repo.listCalls, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(seconds: 61));

    expect(repo.unreadCalls, 1);
    expect(repo.listCalls, 1);
    await unmount(tester);
  });

  testWidgets('the foreground poll refreshes only the unread badge',
      (tester) async {
    await pumpRefresher(tester, user: _owner); // baseline: 2 each

    await tester.pump(const Duration(seconds: 61));
    await tester.pump();

    expect(repo.unreadCalls, 3);
    expect(repo.listCalls, 2, reason: 'the poll must not refetch the list');
    await unmount(tester);
  });

  testWidgets('pausing stops the poll; resuming restarts it', (tester) async {
    await pumpRefresher(tester, user: _owner); // baseline: 2 each

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 120));
    expect(repo.unreadCalls, 2, reason: 'no polling in the background');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(); // resume refresh (badge + list)
    expect(repo.unreadCalls, 3);
    expect(repo.listCalls, 3);

    await tester.pump(const Duration(seconds: 61));
    await tester.pump();
    expect(repo.unreadCalls, 4, reason: 'polling restarted after resume');
    await unmount(tester);
  });

  testWidgets('signing in mid-session pulls a fresh badge and list',
      (tester) async {
    await pumpRefresher(tester);
    expect(repo.unreadCalls, 1);

    auth.setUser(_owner);
    await tester.pump();

    expect(repo.unreadCalls, 2);
    expect(repo.listCalls, 2);

    // And the poll is now live.
    await tester.pump(const Duration(seconds: 61));
    await tester.pump();
    expect(repo.unreadCalls, 3);
    await unmount(tester);
  });
}
