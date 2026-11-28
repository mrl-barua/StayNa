import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/swipe_actions.dart';
import '../../../l10n/l10n.dart';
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
  final _controller = ScrollController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  @override
  void dispose() {
    _search.dispose();
    _controller
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    // Pre-fetch the next page slightly before the very end for a seamless feel.
    if (position.pixels >= position.maxScrollExtent - 240) {
      ref.read(notificationsProvider.notifier).loadMore();
    }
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
        title: Text(dialogContext.l10n.notificationsDismissTitle),
        content: Text(dialogContext.l10n.notificationsDismissBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.l10n.commonCancel),
          ),
          AppButton(
            kind: AppButtonKind.dangerConfirm,
            label: dialogContext.l10n.notificationsDismiss,
            onPressed: () => Navigator.pop(dialogContext, true),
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
          SnackBar(content: Text(context.l10n.notificationsDismissed)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(apiErrorMessage(e, context.l10n))));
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
    final l10n = context.l10n;
    final notifications = ref.watch(notificationsProvider);
    final hasUnread =
        notifications.valueOrNull?.items.any((n) => n.isUnread) ?? false;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.notificationsTitle,
        // The tenant's Alerts tab is a root; the owner pushes /notifications
        // from the bell and needs the way back.
        root: GoRouterState.of(context).matchedLocation == '/t/alerts',
        actions: [
          if (hasUnread)
            Center(
              child: AppButton(
                kind: AppButtonKind.plain,
                label: l10n.notificationsMarkAllRead,
                onPressed: _markAllRead,
              ),
            ),
        ],
      ),
      // skipError keeps the loaded pages on a failed loadMore (the error
      // surfaces inline in the footer instead).
      body: notifications.when(
        skipError: true,
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(notificationsProvider),
        ),
        data: (state) {
          final all = state.items;
          if (all.isEmpty) {
            return RefreshableEmpty(
              onRefresh: _refresh,
              child: EmptyStateView(
                title: l10n.notificationsEmptyTitle,
                message: l10n.notificationsEmptyBody,
              ),
            );
          }
          final filtered = filterNotifications(all, _query);
          return Column(
            children: [
              SearchField(
                controller: _search,
                hint: l10n.notificationsSearchHint,
                onChanged: (value) => setState(() => _query = value),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? RefreshableEmpty(
                        onRefresh: _refresh,
                        child: EmptyStateView(
                          title: l10n.searchNoMatchesTitle,
                          message: l10n.notificationsNoMatchesBody,
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _refresh,
                        child: SwipeActionsGroup(
                          child: ListView(
                            controller: _controller,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              Insets.lg,
                              Insets.md,
                              Insets.lg,
                              navBarInset(context),
                            ),
                            children: [
                              AppCard(
                                padding: const EdgeInsets.symmetric(
                                  vertical: Insets.sm,
                                ),
                                child: Column(
                                  children: [
                                    for (final n in filtered)
                                      SwipeActions(
                                        id: n.id,
                                        editLabel: l10n.notificationsMarkRead,
                                        editIcon: Icons.done_all,
                                        onEdit: n.isUnread
                                            ? () => _markRead(n.id)
                                            : null,
                                        destructiveLabel:
                                            l10n.notificationsDismiss,
                                        destructiveIcon: Icons.clear,
                                        onDestructive: () =>
                                            _dismiss(context, n.id),
                                        child: _NotificationRow(
                                          notification: n,
                                          onTap: () => _open(context, n),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              LoadMoreFooter(
                                noun: l10n.nounNotifications,
                                hasMore: state.hasMore,
                                loading: state.loadingMore,
                                failed: notifications.hasError,
                                onLoadMore: () => ref
                                    .read(notificationsProvider.notifier)
                                    .loadMore(),
                              ),
                            ],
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
    return ListRow(
      onTap: onTap,
      title: notification.title,
      subtitle: '${notification.body}\n'
          '${formatRelativeDate(context.l10n, notification.createdAt)}',
      // The unread dot; its label puts the state in the row's semantics.
      trailing: notification.isUnread
          ? Semantics(
              label: context.l10n.notificationsUnread,
              child: Container(
                width: Insets.sm,
                height: Insets.sm,
                decoration: ShapeDecoration(
                  color: context.colors.accent,
                  shape: const CircleBorder(),
                ),
              ),
            )
          : null,
    );
  }
}
