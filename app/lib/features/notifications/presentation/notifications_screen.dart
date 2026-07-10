import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/swipe_actions.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../application/notifications_providers.dart';
import '../data/notifications_repository.dart';
import '../domain/models.dart';

/// Client-side search over the loaded notifications: matches the title or the
/// body text.
List<AppNotification> filterNotifications(
  List<AppNotification> items,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return items;
  return [
    for (final n in items)
      if (n.title.toLowerCase().contains(q) ||
          n.body.toLowerCase().contains(q))
        n,
  ];
}

/// In-app notification centre, shared by both roles (each user only ever sees
/// their own rows). The tenant reaches it as the Alerts tab; the owner pushes
/// it from the app-bar bell. Swipe right marks a row read; swipe left dismisses
/// (removes) it; tapping marks it read and opens its target (ticket / bill /
/// payment review).
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _markRead(String id) async {
    await ref.read(notificationsRepositoryProvider).markRead(id);
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadCountProvider);
  }

  Future<void> _markAllRead() async {
    Haptics.impact();
    await ref.read(notificationsRepositoryProvider).markAllRead();
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadCountProvider);
  }

  /// Swipe-away: removes the notification (distinct from mark-read — this drops
  /// the row entirely via DELETE /notifications/:id, with no undo), so it
  /// confirms first like every other destructive swipe (DESIGN.md).
  Future<void> _dismiss(BuildContext context, String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Dismiss this notification?'),
        content: const Text('It is removed from the list permanently.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: dialogContext.colors.danger,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Dismiss'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    Haptics.warning();
    try {
      await ref.read(notificationsRepositoryProvider).dismiss(id);
      ref.invalidate(notificationsProvider);
      ref.invalidate(unreadCountProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notification dismissed')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  void _open(BuildContext context, AppNotification n) {
    if (n.isUnread) _markRead(n.id);
    final role =
        ref.read(authControllerProvider).valueOrNull?.role ?? UserRole.tenant;
    final route = n.targetRoute(role);
    if (route != null) context.push(route);
  }

  Future<void> _refresh() {
    ref.invalidate(unreadCountProvider);
    return ref.refresh(notificationsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final notifications = ref.watch(notificationsProvider);
    final hasUnread =
        notifications.valueOrNull?.any((n) => n.isUnread) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: notifications.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(notificationsProvider),
        ),
        data: (all) {
          if (all.isEmpty) {
            return RefreshableEmpty(
              onRefresh: _refresh,
              child: const EmptyStateView(
                icon: Icons.notifications_none_outlined,
                title: 'No notifications',
                message: 'Reminders, payment updates and ticket activity '
                    'will show up here.',
              ),
            );
          }
          final filtered = filterNotifications(all, _query);
          return Column(
            children: [
              SearchField(
                controller: _search,
                hint: 'Search notifications',
                onChanged: (value) => setState(() => _query = value),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? RefreshableEmpty(
                        onRefresh: _refresh,
                        child: const EmptyStateView(
                          icon: Icons.search_off_outlined,
                          title: 'No matches',
                          message: 'No notifications match your search.',
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _refresh,
                        child: SwipeActionsGroup(
                          child: ListView.builder(
                            padding: EdgeInsets.only(
                                bottom: navBarInset(context) + 24),
                            itemCount: filtered.length,
                            itemBuilder: (context, i) {
                              final n = filtered[i];
                              return SwipeActions(
                                id: n.id,
                                editLabel: 'Mark read',
                                editIcon: Icons.done_all,
                                onEdit:
                                    n.isUnread ? () => _markRead(n.id) : null,
                                destructiveLabel: 'Dismiss',
                                destructiveIcon: Icons.clear,
                                onDestructive: () => _dismiss(context, n.id),
                                child: _NotificationRow(
                                  notification: n,
                                  onTap: () => _open(context, n),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final unread = notification.isUnread;
    return Column(
      children: [
        Material(
          // Unread rows get a faint accent wash; read rows sit on the surface.
          color: unread
              ? colors.accent.withValues(alpha: 0.06)
              : Colors.transparent,
          child: ListTile(
            onTap: onTap,
            minVerticalPadding: 12,
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.divider, width: 0.5),
              ),
              child: Icon(notification.kind.icon, color: colors.textSecondary),
            ),
            title: Text(
              notification.title,
              style: theme.textTheme.titleMedium!.copyWith(
                fontWeight: unread ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${notification.body}\n'
                '${formatRelativeDate(notification.createdAt)}',
                style: theme.textTheme.bodySmall!
                    .copyWith(color: colors.textSecondary),
              ),
            ),
            isThreeLine: true,
            trailing: unread
                ? Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors.accent,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}
