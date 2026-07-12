import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/visitor_passes_providers.dart';
import '../data/visitor_passes_repository.dart';
import '../domain/models.dart';
import 'widgets/visitor_pass_widgets.dart';

enum _Filter { pending, decided }

/// Owner's visitor-pass queue across all houses: Pending first (the review
/// queue), Decided for history. Approve/deny mirror the pending-payment
/// decision UX (confirm-gated approve, deny with an optional note).
class OwnerVisitorPassesScreen extends ConsumerStatefulWidget {
  const OwnerVisitorPassesScreen({super.key});

  @override
  ConsumerState<OwnerVisitorPassesScreen> createState() =>
      _OwnerVisitorPassesScreenState();
}

class _OwnerVisitorPassesScreenState
    extends ConsumerState<OwnerVisitorPassesScreen> {
  _Filter _filter = _Filter.pending;
  final _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  @override
  void dispose() {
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
      ref.read(ownerVisitorPassesProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final passes = ref.watch(ownerVisitorPassesProvider);
    // Counts surface the loaded queue size in the filter itself; plain labels
    // while loading so the control never jumps.
    final loaded = passes.valueOrNull?.items;
    final pendingCount = loaded?.where((p) => p.isPending).length;
    final decidedCount = loaded?.where((p) => !p.isPending).length;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.visitorPassesTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<_Filter>(
              segments: [
                ButtonSegment(
                  value: _Filter.pending,
                  label: Text(pendingCount == null
                      ? l10n.visitorPassFilterPending
                      : l10n.visitorPassFilterPendingCount(pendingCount)),
                ),
                ButtonSegment(
                  value: _Filter.decided,
                  label: Text(decidedCount == null
                      ? l10n.visitorPassFilterDecided
                      : l10n.visitorPassFilterDecidedCount(decidedCount)),
                ),
              ],
              selected: {_filter},
              onSelectionChanged: (selection) =>
                  setState(() => _filter = selection.first),
            ),
          ),
          Expanded(
            // skipError keeps the loaded pages on a failed loadMore (the
            // error surfaces inline in the footer instead).
            child: passes.when(
              skipError: true,
              loading: () => const SkeletonList(),
              error: (error, _) => ErrorRetryView(
                error: error,
                onRetry: () => ref.invalidate(ownerVisitorPassesProvider),
              ),
              data: (state) {
                final rows = _filter == _Filter.pending
                    ? [for (final p in state.items) if (p.isPending) p]
                    : [for (final p in state.items) if (!p.isPending) p];
                if (rows.isEmpty) {
                  return RefreshableEmpty(
                    onRefresh: () =>
                        ref.refresh(ownerVisitorPassesProvider.future),
                    child: _filter == _Filter.pending
                        ? EmptyStateView(
                            icon: Icons.badge_outlined,
                            title: l10n.visitorPassEmptyPendingTitle,
                            message: l10n.visitorPassEmptyPendingBody,
                          )
                        : EmptyStateView(
                            icon: Icons.history,
                            title: l10n.visitorPassEmptyDecidedTitle,
                            message: l10n.visitorPassEmptyDecidedBody,
                          ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () =>
                      ref.refresh(ownerVisitorPassesProvider.future),
                  child: ListView(
                    controller: _controller,
                    children: [
                      for (final pass in rows) _OwnerPassCard(pass: pass),
                      LoadMoreFooter(
                        noun: l10n.visitorPassNounPlural,
                        hasMore: state.hasMore,
                        loading: state.loadingMore,
                        failed: passes.hasError,
                        onLoadMore: () => ref
                            .read(ownerVisitorPassesProvider.notifier)
                            .loadMore(),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _OwnerPassCard extends ConsumerStatefulWidget {
  const _OwnerPassCard({required this.pass});

  final VisitorPass pass;

  @override
  ConsumerState<_OwnerPassCard> createState() => _OwnerPassCardState();
}

class _OwnerPassCardState extends ConsumerState<_OwnerPassCard> {
  bool _busy = false;

  Future<void> _decide(
    Future<void> Function() action,
    String message,
  ) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(ownerVisitorPassesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approve() async {
    final pass = widget.pass;
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.visitorPassApproveConfirmTitle),
        content: Text(l10n.visitorPassApproveConfirmBody(
          pass.visitorName,
          pass.tenantName ?? l10n.visitorPassDefaultTenantLabel,
          formatDate(pass.visitDate),
          l10n.visitorPassDurationDays(pass.durationDays),
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.visitorPassApproveButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _decide(
      () => ref.read(visitorPassesRepositoryProvider).approve(pass.id),
      l10n.visitorPassApprovedSnackbar,
    );
  }

  Future<void> _openDenySheet() async {
    final l10n = context.l10n;
    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => const _DenyNoteSheet(),
    );
    if (note == null || !mounted) return;
    await _decide(
      () => ref
          .read(visitorPassesRepositoryProvider)
          .deny(widget.pass.id, note: note),
      l10n.visitorPassDeniedSnackbar,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pass = widget.pass;
    final theme = Theme.of(context);
    final colors = context.colors;
    final l10n = context.l10n;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  visitorPassStatusBadge(context, pass.status),
                  Text(formatRelativeDate(context.l10n, pass.createdAt),
                      style: theme.textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: 8),
              Text(pass.visitorName, style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(
                l10n.visitorPassVisitSummary(
                  formatDate(pass.visitDate),
                  l10n.visitorPassDurationDays(pass.durationDays),
                ),
                style: theme.textTheme.bodyMedium!
                    .copyWith(color: colors.textSecondary),
              ),
              if (pass.tenantName != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '${l10n.visitorPassRequestedBy(pass.tenantName!)} · '
                    '${pass.roomName ?? ''}, ${pass.houseName ?? ''}',
                    style: theme.textTheme.bodySmall!
                        .copyWith(color: colors.textSecondary),
                  ),
                ),
              if (pass.note != null && pass.note!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(pass.note!, style: theme.textTheme.bodyMedium),
                ),
              if (pass.status == VisitorPassStatus.denied &&
                  pass.decisionNote != null &&
                  pass.decisionNote!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.visitorPassDeniedNotePrefix(pass.decisionNote!),
                    style: theme.textTheme.bodyMedium!
                        .copyWith(color: colors.danger),
                  ),
                ),
              if (pass.isPending) ...[
                const SizedBox(height: 12),
                if (_busy)
                  const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _openDenySheet,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colors.danger,
                          ),
                          child: Text(l10n.visitorPassDenyEllipsisButton),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _approve,
                          child: Text(l10n.visitorPassApproveButton),
                        ),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
        Divider(height: 0.5, indent: 16, color: colors.divider),
      ],
    );
  }
}

/// Denial note is optional (unlike payment rejection) — an empty note denies
/// without a reason.
class _DenyNoteSheet extends StatefulWidget {
  const _DenyNoteSheet();

  @override
  State<_DenyNoteSheet> createState() => _DenyNoteSheetState();
}

class _DenyNoteSheetState extends State<_DenyNoteSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _confirm() => Navigator.pop(context, _note.text.trim());

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledTextField(
              label: l10n.visitorPassDenyNoteLabel,
              controller: _note,
              hint: l10n.visitorPassDenyNoteHint,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _confirm,
              style: FilledButton.styleFrom(
                backgroundColor: context.colors.danger,
              ),
              child: Text(l10n.visitorPassDenyButton),
            ),
          ],
        ),
      ),
    );
  }
}
