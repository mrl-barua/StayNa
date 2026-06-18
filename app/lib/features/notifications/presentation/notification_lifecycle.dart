import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../application/notifications_providers.dart';

/// Bridge until native push (FCM/APNs) lands: keeps the unread badge and the
/// notifications list fresh without a manual navigation. Refreshes on app
/// resume and on a slow periodic poll while foregrounded — but only when a user
/// is signed in (polling the API while logged out would just 401).
///
/// Wraps the app so the refresh applies to whichever surface is visible (the
/// owner's bell, the tenant's Alerts tab). It renders [child] unchanged.
class NotificationLifecycleRefresher extends ConsumerStatefulWidget {
  const NotificationLifecycleRefresher({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NotificationLifecycleRefresher> createState() =>
      _NotificationLifecycleRefresherState();
}

class _NotificationLifecycleRefresherState
    extends ConsumerState<NotificationLifecycleRefresher>
    with WidgetsBindingObserver {
  /// How often to re-check the unread count while the app is foregrounded.
  static const _pollInterval = Duration(seconds: 60);

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Start polling on first frame if already authenticated (e.g. a restored
    // session); the auth listener below handles later sign-in/out.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPolling());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool get _signedIn => ref.read(authControllerProvider).valueOrNull != null;

  void _refresh() {
    if (!_signedIn) return;
    ref.invalidate(unreadCountProvider);
    ref.invalidate(notificationsProvider);
  }

  /// Run the timer only while signed in; cancel it otherwise.
  void _syncPolling() {
    if (_signedIn) {
      _timer ??= Timer.periodic(_pollInterval, (_) {
        // Refresh just the badge on the cadence; the full list refreshes on
        // resume and when the user opens the notifications screen.
        if (_signedIn) ref.invalidate(unreadCountProvider);
      });
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _syncPolling();
    } else if (state == AppLifecycleState.paused) {
      // Stop polling in the background; resume restarts it.
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Start/stop the poll as auth state flips (login grants access, logout
    // revokes it) and pull a fresh count the moment a session begins.
    ref.listen(authControllerProvider, (previous, next) {
      final wasSignedIn = previous?.valueOrNull != null;
      final nowSignedIn = next.valueOrNull != null;
      if (nowSignedIn && !wasSignedIn) _refresh();
      _syncPolling();
    });
    return widget.child;
  }
}
