import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../application/tickets_providers.dart';
import '../data/tickets_repository.dart';
import '../domain/models.dart';
import 'widgets/ticket_widgets.dart';

/// Ticket thread, shared by both roles; the owner also moves the status.
class TicketDetailScreen extends ConsumerStatefulWidget {
  const TicketDetailScreen({super.key, required this.ticketId});

  final String ticketId;

  @override
  ConsumerState<TicketDetailScreen> createState() =>
      _TicketDetailScreenState();
}

class _TicketDetailScreenState extends ConsumerState<TicketDetailScreen> {
  final _comment = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refreshLists() async {
    ref.invalidate(myTicketsProvider);
    ref.invalidate(ownerTicketsProvider);
    // Refetch (not just invalidate) so callers can react once the new data
    // is actually on screen, e.g. to scroll to a fresh comment.
    ref.invalidate(ticketDetailProvider(widget.ticketId));
    await ref.read(ticketDetailProvider(widget.ticketId).future);
  }

  Future<bool> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      await _refreshLists();
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setStatus(TicketStatus status) async {
    final l10n = context.l10n;
    final ok = await _run(() => ref
        .read(ticketsRepositoryProvider)
        .updateStatus(widget.ticketId, status));
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(switch (status) {
          TicketStatus.open => l10n.ticketsReopenedSnackbar,
          TicketStatus.inProgress => l10n.ticketsMarkedInProgressSnackbar,
          TicketStatus.resolved => l10n.ticketsResolvedSnackbar,
        }),
      ));
    }
  }

  Future<void> _sendComment() async {
    final body = _comment.text.trim();
    if (body.isEmpty) return;
    final ok = await _run(() =>
        ref.read(ticketsRepositoryProvider).addComment(widget.ticketId, body));
    if (!ok || !mounted) return; // keep the draft so the user can retry
    _comment.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final ticket = ref.watch(ticketDetailProvider(widget.ticketId));
    final isOwner = ref.watch(authControllerProvider).valueOrNull?.role ==
        UserRole.owner;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.ticketsDetailTitle)),
      body: ticket.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () =>
              ref.invalidate(ticketDetailProvider(widget.ticketId)),
        ),
        // Pull-to-refresh fetches the other party's new comments without
        // leaving the thread.
        data: (ticket) => RefreshIndicator(
          onRefresh: () =>
              ref.refresh(ticketDetailProvider(widget.ticketId).future),
          child: _TicketBody(
            ticket: ticket,
            isOwner: isOwner,
            scrollController: _scroll,
          ),
        ),
      ),
      bottomNavigationBar: ticket.valueOrNull == null
          ? null
          : _BottomActions(
              ticket: ticket.value!,
              isOwner: isOwner,
              busy: _busy,
              comment: _comment,
              onSetStatus: _setStatus,
              onSendComment: _sendComment,
            ),
    );
  }
}

class _TicketBody extends StatelessWidget {
  const _TicketBody({
    required this.ticket,
    required this.isOwner,
    required this.scrollController,
  });

  final Ticket ticket;
  final bool isOwner;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final l10n = context.l10n;
    return ListView(
      controller: scrollController,
      // Short threads don't fill the viewport; keep the pull gesture working.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(ticket.title, style: theme.textTheme.titleLarge),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: ticketStatusBadge(context, ticket.status),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(ticketCategoryIcon(ticket.category),
                  size: 16, color: colors.textSecondary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${ticketCategoryLabel(context, ticket.category)} · '
                  '${l10n.ticketsFiledOn(formatDate(ticket.createdAt))}',
                  style: theme.textTheme.bodySmall!
                      .copyWith(color: colors.textSecondary),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: TicketStatusStepper(status: ticket.status),
        ),
        if (isOwner && ticket.tenantName != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.divider, width: 0.5),
              ),
              child: Row(
                children: [
                  Icon(Icons.person_outline,
                      size: 20, color: colors.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ticket.tenantName!,
                            style: theme.textTheme.labelMedium),
                        Text(
                          '${ticket.roomName}, ${ticket.houseName}',
                          style: theme.textTheme.bodySmall!
                              .copyWith(color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(ticket.description, style: theme.textTheme.bodyLarge),
        ),
        if (ticket.photoPaths.isNotEmpty)
          SizedBox(
            height: 96,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final path in ticket.photoPaths)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => showAuthImageViewer(context, path),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 96,
                          height: 96,
                          child: AuthImage(path: path, cacheWidth: 96),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        SectionHeader(
          title: l10n.ticketsCommentsHeader,
          trailing: ticket.comments.isEmpty
              ? null
              : Text(
                  '${ticket.comments.length}',
                  style: theme.textTheme.labelSmall!
                      .copyWith(color: colors.textSecondary),
                ),
        ),
        if (ticket.comments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              children: [
                Icon(Icons.chat_bubble_outline,
                    size: 32, color: colors.textSecondary),
                const SizedBox(height: 8),
                Text(
                  isOwner
                      ? l10n.ticketsNoCommentsOwner
                      : l10n.ticketsNoCommentsTenant,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall!
                      .copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
        for (final comment in ticket.comments)
          _CommentBubble(
            comment: comment,
            mine: comment.isOwner == isOwner,
          ),
      ],
    );
  }
}

/// Chat-style bubble: the viewer's own comments sit right in an accent tint,
/// the other party's sit left on a bordered surface with author + avatar.
class _CommentBubble extends StatelessWidget {
  const _CommentBubble({required this.comment, required this.mine});

  final TicketComment comment;
  final bool mine;

  String get _initials {
    final parts = comment.authorName.trim().split(RegExp(r'\s+'));
    final letters = [
      for (final part in parts.take(2))
        if (part.isNotEmpty) part[0].toUpperCase(),
    ];
    return letters.join();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final bubble = Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: mine ? colors.accent.withValues(alpha: 0.10) : colors.surface,
        border: mine ? null : Border.all(color: colors.divider, width: 0.5),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(12),
          topRight: const Radius.circular(12),
          bottomLeft: Radius.circular(mine ? 12 : 4),
          bottomRight: Radius.circular(mine ? 4 : 12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                comment.isOwner
                    ? context.l10n.ticketsAuthorOwnerSuffix(comment.authorName)
                    : comment.authorName,
                style: theme.textTheme.labelSmall!.copyWith(
                  color: comment.isOwner ? colors.accent : colors.textSecondary,
                ),
              ),
            ),
          Text(comment.body, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 2),
          Text(
            formatRelativeDate(context.l10n, comment.createdAt),
            style: theme.textTheme.bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        mainAxisAlignment:
            mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mine) ...[
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.background,
                shape: BoxShape.circle,
                border: Border.all(color: colors.divider, width: 0.5),
              ),
              child: Text(
                _initials,
                style: theme.textTheme.labelSmall!
                    .copyWith(color: colors.textSecondary),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.72,
              ),
              child: bubble,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.ticket,
    required this.isOwner,
    required this.busy,
    required this.comment,
    required this.onSetStatus,
    required this.onSendComment,
  });

  final Ticket ticket;
  final bool isOwner;
  final bool busy;
  final TextEditingController comment;
  final void Function(TicketStatus) onSetStatus;
  final VoidCallback onSendComment;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.divider, width: 0.5)),
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: MediaQuery.of(context).viewInsets.bottom + 8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isOwner) ...[
                Row(
                  children: [
                    if (ticket.status == TicketStatus.open) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () => onSetStatus(TicketStatus.inProgress),
                          icon: const Icon(Icons.timelapse, size: 18),
                          label: Text(l10n.ticketsStartProgressButton),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    if (!ticket.isResolved)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: busy
                              ? null
                              : () => onSetStatus(TicketStatus.resolved),
                          icon: const Icon(Icons.check, size: 18),
                          label: Text(l10n.ticketsMarkResolvedButton),
                        ),
                      ),
                    if (ticket.isResolved)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () => onSetStatus(TicketStatus.open),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: Text(l10n.ticketsReopenButton),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: comment,
                      enabled: !busy,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: l10n.ticketsCommentHint,
                        hintStyle: Theme.of(context)
                            .textTheme
                            .bodyLarge!
                            .copyWith(color: colors.textSecondary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: l10n.ticketsSendTooltip,
                    onPressed: busy ? null : onSendComment,
                    icon: const Icon(Icons.arrow_upward),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
