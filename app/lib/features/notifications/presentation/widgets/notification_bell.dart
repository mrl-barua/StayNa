import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../l10n/l10n.dart';
import '../../application/notifications_providers.dart';

/// Header bell with an unread badge, the owner's notification surface (the
/// owner shell has no Alerts tab). Pushes the shared notifications screen.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    return CircleButton(
      icon: Icons.notifications_outlined,
      tooltip: context.l10n.notificationsBellTooltip(unread),
      badgeCount: unread,
      onPressed: () => context.push('/notifications'),
    );
  }
}
