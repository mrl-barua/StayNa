import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/skeleton.dart';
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
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _refreshLists() {
    ref.invalidate(ticketDetailProvider(widget.ticketId));
    ref.invalidate(myTicketsProvider);
    ref.invalidate(ownerTicketsProvider);
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      _refreshLists();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setStatus(TicketStatus status) {
    return _run(() => ref
        .read(ticketsRepositoryProvider)
        .updateStatus(widget.ticketId, status));
  }

  Future<void> _sendComment() async {
    final body = _comment.text.trim();
    if (body.isEmpty) return;
    await _run(() =>
        ref.read(ticketsRepositoryProvider).addComment(widget.ticketId, body));
    if (mounted) _comment.clear();
  }

  @override
  Widget build(BuildContext context) {
    final ticket = ref.watch(ticketDetailProvider(widget.ticketId));
    final isOwner = ref.watch(authControllerProvider).valueOrNull?.role ==
        UserRole.owner;

    return Scaffold(
      appBar: AppBar(title: const Text('Ticket')),
      body: ticket.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () =>
              ref.invalidate(ticketDetailProvider(widget.ticketId)),
        ),
        data: (ticket) => _TicketBody(ticket: ticket, isOwner: isOwner),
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
  const _TicketBody({required this.ticket, required this.isOwner});

  final Ticket ticket;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(ticket.title, style: theme.textTheme.titleLarge),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(ticketCategoryIcon(ticket.category),
                  size: 16, color: colors.textSecondary),
              const SizedBox(width: 4),
              Text(
                '${ticket.category.label} · Filed ${formatDate(ticket.createdAt)}',
                style: theme.textTheme.bodySmall!
                    .copyWith(color: colors.textSecondary),
              ),
              const SizedBox(width: 8),
              ticketStatusBadge(context, ticket.status),
            ],
          ),
        ),
        if (isOwner && ticket.tenantName != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'From ${ticket.tenantName} · ${ticket.roomName}, '
              '${ticket.houseName}',
              style: theme.textTheme.bodySmall!
                  .copyWith(color: colors.textSecondary),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(ticket.description, style: theme.textTheme.bodyMedium),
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
                          child: AuthImage(path: path),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        const SectionHeader(title: 'Comments'),
        if (ticket.comments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'No comments yet.',
              style: theme.textTheme.bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
          ),
        for (final comment in ticket.comments) _CommentRow(comment: comment),
      ],
    );
  }
}

class _CommentRow extends StatelessWidget {
  const _CommentRow({required this.comment});

  final TicketComment comment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                comment.isOwner ? '${comment.authorName} (owner)' : comment.authorName,
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(width: 8),
              Text(
                formatDate(comment.createdAt),
                style: theme.textTheme.bodySmall!
                    .copyWith(color: colors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(comment.body, style: theme.textTheme.bodyMedium),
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
    return SafeArea(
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
                      child: OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => onSetStatus(TicketStatus.inProgress),
                        child: const Text('Start progress'),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (!ticket.isResolved)
                    Expanded(
                      child: FilledButton(
                        onPressed: busy
                            ? null
                            : () => onSetStatus(TicketStatus.resolved),
                        child: const Text('Mark resolved'),
                      ),
                    ),
                  if (ticket.isResolved)
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            busy ? null : () => onSetStatus(TicketStatus.open),
                        child: const Text('Reopen ticket'),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: comment,
                    enabled: !busy,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Add a comment…',
                      hintStyle: Theme.of(context)
                          .textTheme
                          .bodyLarge!
                          .copyWith(color: colors.textSecondary),
                    ),
                    onSubmitted: (_) => onSendComment(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send',
                  onPressed: busy ? null : onSendComment,
                  icon: const Icon(Icons.arrow_upward),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
