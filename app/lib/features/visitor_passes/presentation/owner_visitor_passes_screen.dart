import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/pill_nav_bar.dart';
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
      appBar: AppTopBar(title: l10n.visitorPassesTitle),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Insets.lg,
              Insets.sm,
              Insets.lg,
              Insets.xs,
            ),
            child: SegmentedControl<_Filter>(
              segments: {
                _Filter.pending: pendingCount == null
                    ? l10n.visitorPassFilterPending
                    : l10n.visitorPassFilterPendingCount(pendingCount),
                _Filter.decided: decidedCount == null
                    ? l10n.visitorPassFilterDecided
                    : l10n.visitorPassFilterDecidedCount(decidedCount),
              },
              selected: _filter,
              onChanged: (filter) => setState(() => _filter = filter),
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
                            title: l10n.visitorPassEmptyPendingTitle,
                            message: l10n.visitorPassEmptyPendingBody,
                          )
                        : EmptyStateView(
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
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      Insets.lg,
                      Insets.md,
                      Insets.lg,
                      navBarInset(context),
                    ),
                    children: [
                      for (final pass in rows) ...[
                        _OwnerPassCard(pass: pass),
                        Gaps.h12,
                      ],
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
    final tenant = pass.tenantName;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (tenant != null) ...[AppAvatar(name: tenant), Gaps.w12],
              Expanded(
                child: tenant == null
                    ? const SizedBox.shrink()
                    : Text(
                        '${l10n.visitorPassRequestedBy(tenant)} · '
                        '${pass.roomName ?? ''}, ${pass.houseName ?? ''}',
                        style: theme.textTheme.bodySmall,
                      ),
              ),
              Gaps.w12,
              visitorPassStatusBadge(context, pass.status),
            ],
          ),
          Gaps.h12,
          Text(pass.visitorName, style: theme.textTheme.titleLarge),
          Gaps.h4,
          Text(
            l10n.visitorPassVisitSummary(
              formatDate(pass.visitDate),
              l10n.visitorPassDurationDays(pass.durationDays),
            ),
            style: theme.textTheme.bodyLarge,
          ),
          if (pass.note != null && pass.note!.isNotEmpty) ...[
            Gaps.h4,
            Text(pass.note!, style: theme.textTheme.bodyMedium),
          ],
          if (pass.status == VisitorPassStatus.denied &&
              pass.decisionNote != null &&
              pass.decisionNote!.isNotEmpty) ...[
            Gaps.h4,
            Text(
              l10n.visitorPassDeniedNotePrefix(pass.decisionNote!),
              style:
                  theme.textTheme.bodyMedium!.copyWith(color: colors.danger),
            ),
          ],
          Gaps.h8,
          Text(
            formatRelativeDate(l10n, pass.createdAt),
            style: theme.textTheme.bodySmall,
          ),
          if (pass.isPending) ...[
            Gaps.h16,
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    kind: AppButtonKind.danger,
                    label: l10n.visitorPassDenyEllipsisButton,
                    onPressed: _busy ? null : _openDenySheet,
                  ),
                ),
                Gaps.w12,
                Expanded(
                  child: AppButton(
                    label: l10n.visitorPassApproveButton,
                    busy: _busy,
                    onPressed: _approve,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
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
        left: Insets.lg,
        right: Insets.lg,
        top: Insets.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + Insets.lg,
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
            Gaps.h16,
            AppButton(
              kind: AppButtonKind.dangerConfirm,
              label: l10n.visitorPassDenyButton,
              onPressed: _confirm,
            ),
          ],
        ),
      ),
    );
  }
}
