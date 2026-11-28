import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/section_widgets.dart';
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
    final loaded = ticket.valueOrNull;

    return Scaffold(
      appBar: AppTopBar(
        title: context.l10n.ticketsDetailTitle,
        actions: [
          if (loaded != null)
            Center(child: ticketStatusBadge(context, loaded.status)),
        ],
      ),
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
            busy: _busy,
            onSetStatus: _setStatus,
            scrollController: _scroll,
          ),
        ),
      ),
      bottomNavigationBar: loaded == null
          ? null
          : _Composer(
              busy: _busy,
              comment: _comment,
              onSendComment: _sendComment,
            ),
    );
  }
}

class _TicketBody extends StatelessWidget {
  const _TicketBody({
    required this.ticket,
    required this.isOwner,
    required this.busy,
    required this.onSetStatus,
    required this.scrollController,
  });

  final Ticket ticket;
  final bool isOwner;
  final bool busy;
  final void Function(TicketStatus) onSetStatus;
  final ScrollController scrollController;

  /// Photo tile edge.
  static const double _photo = 96;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return ListView(
      controller: scrollController,
      // Short threads don't fill the viewport; keep the pull gesture working.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(top: Insets.sm, bottom: navBarInset(context)),
      children: [
        Padding(
          padding: Insets.screenH,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${ticketCategoryLabel(context, ticket.category)} · '
                  '${l10n.ticketsFiledOn(formatDate(ticket.createdAt))}',
                  style: text.bodySmall,
                ),
                Gaps.h8,
                Text(ticket.title, style: text.headlineSmall),
                Gaps.h12,
                Text(ticket.description, style: text.bodyLarge),
                Gaps.h16,
                TicketStatusStepper(status: ticket.status),
                // The owner moves the status one step at a time. The send
                // button is this screen's accent, so these are ink and plain;
                // stacked full-width so the Filipino labels fit.
                if (isOwner) ...[
                  Gaps.h16,
                  if (ticket.status == TicketStatus.open) ...[
                    AppButton(
                      kind: AppButtonKind.plain,
                      label: l10n.ticketsStartProgressButton,
                      onPressed: busy
                          ? null
                          : () => onSetStatus(TicketStatus.inProgress),
                    ),
                    Gaps.h8,
                  ],
                  if (ticket.isResolved)
                    AppButton(
                      kind: AppButtonKind.plain,
                      label: l10n.ticketsReopenButton,
                      onPressed:
                          busy ? null : () => onSetStatus(TicketStatus.open),
                    )
                  else
                    AppButton(
                      kind: AppButtonKind.ink,
                      label: l10n.ticketsMarkResolvedButton,
                      onPressed: busy
                          ? null
                          : () => onSetStatus(TicketStatus.resolved),
                    ),
                ],
              ],
            ),
          ),
        ),
        if (isOwner && ticket.tenantName != null) ...[
          Gaps.h12,
          Padding(
            padding: Insets.screenH,
            child: AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.sm),
              child: ListRow(
                leading: AppAvatar(name: ticket.tenantName!),
                title: ticket.tenantName!,
                subtitle: '${ticket.roomName}, ${ticket.houseName}',
              ),
            ),
          ),
        ],
        if (ticket.photoPaths.isNotEmpty) ...[
          Gaps.h12,
          SizedBox(
            height: _photo,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: Insets.screenH,
              itemCount: ticket.photoPaths.length,
              separatorBuilder: (_, _) => Gaps.w8,
              itemBuilder: (context, i) => GestureDetector(
                onTap: () => showAuthImageViewer(context, ticket.photoPaths[i]),
                child: ClipRRect(
                  borderRadius: AppRadius.controlAll,
                  child: SizedBox.square(
                    dimension: _photo,
                    child: AuthImage(
                      path: ticket.photoPaths[i],
                      cacheWidth: _photo.toInt(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        SectionHeader(
          title: l10n.ticketsCommentsHeader,
          trailing: ticket.comments.isEmpty
              ? null
              : Text('${ticket.comments.length}', style: text.bodySmall),
        ),
        if (ticket.comments.isEmpty)
          SectionHint(
            isOwner ? l10n.ticketsNoCommentsOwner : l10n.ticketsNoCommentsTenant,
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

/// One comment in the thread: the viewer's own sit right on an ink card, the
/// other party's sit left on a surface card with their avatar and name.
class _CommentBubble extends StatelessWidget {
  const _CommentBubble({required this.comment, required this.mine});

  final TicketComment comment;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    // Every line on the ink card is set in onInk; the muted small style
    // would not hold contrast there.
    final onCard = mine ? colors.onInk : colors.textPrimary;
    final bubble = AppCard(
      color: mine ? colors.ink : colors.surface,
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mine) ...[
            Text(
              comment.isOwner
                  ? context.l10n.ticketsAuthorOwnerSuffix(comment.authorName)
                  : comment.authorName,
              style: text.labelSmall,
            ),
            Gaps.h4,
          ],
          Text(comment.body, style: text.bodyLarge!.copyWith(color: onCard)),
          Gaps.h4,
          Text(
            formatRelativeDate(context.l10n, comment.createdAt),
            style: mine
                ? text.bodySmall!.copyWith(color: onCard)
                : text.bodySmall,
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Insets.lg,
        0,
        Insets.lg,
        Insets.sm,
      ),
      child: Row(
        mainAxisAlignment:
            mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mine) ...[AppAvatar(name: comment.authorName), Gaps.w8],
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

/// The comment field and its send button, pinned above the tab bar and above
/// the keyboard.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.busy,
    required this.comment,
    required this.onSendComment,
  });

  final bool busy;
  final TextEditingController comment;
  final VoidCallback onSendComment;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: Insets.lg,
          right: Insets.lg,
          top: Insets.sm,
          bottom: MediaQuery.of(context).viewInsets.bottom + Insets.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: comment,
                enabled: !busy,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(hintText: l10n.ticketsCommentHint),
              ),
            ),
            Gaps.w8,
            IconButton(
              tooltip: l10n.ticketsSendTooltip,
              onPressed: busy ? null : onSendComment,
              icon: const Icon(Icons.arrow_upward),
              style: IconButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
                disabledBackgroundColor: colors.sunk,
                disabledForegroundColor: colors.textSecondary,
                fixedSize: const Size.square(Sizes.action),
                shape: const CircleBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
