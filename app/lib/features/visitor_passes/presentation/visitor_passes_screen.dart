import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/visitor_passes_providers.dart';
import '../data/visitor_passes_repository.dart';
import '../domain/models.dart';
import 'widgets/visitor_pass_widgets.dart';

/// Tenant's visitor passes: newest first, cursor-paginated, with a request
/// FAB. A still-pending pass can be withdrawn from its row.
class VisitorPassesScreen extends ConsumerStatefulWidget {
  const VisitorPassesScreen({super.key});

  @override
  ConsumerState<VisitorPassesScreen> createState() =>
      _VisitorPassesScreenState();
}

class _VisitorPassesScreenState extends ConsumerState<VisitorPassesScreen> {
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
      ref.read(myVisitorPassesProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final passes = ref.watch(myVisitorPassesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.visitorPassesTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/t/home/visitor-passes/new'),
        icon: const Icon(Icons.add),
        label: Text(l10n.visitorPassRequestTitle),
      ),
      // skipError keeps the loaded pages on a failed loadMore (the error
      // surfaces inline in the footer instead).
      body: passes.when(
        skipError: true,
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(myVisitorPassesProvider),
        ),
        data: (state) {
          if (state.items.isEmpty) {
            return RefreshableEmpty(
              onRefresh: () => ref.refresh(myVisitorPassesProvider.future),
              child: EmptyStateView(
                icon: Icons.badge_outlined,
                title: l10n.visitorPassEmptyTitle,
                message: l10n.visitorPassEmptyBody,
                actionLabel: l10n.visitorPassRequestTitle,
                onAction: () => context.push('/t/home/visitor-passes/new'),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(myVisitorPassesProvider.future),
            child: ListView(
              controller: _controller,
              children: [
                for (final pass in state.items) _PassCard(pass: pass),
                LoadMoreFooter(
                  noun: l10n.visitorPassNounPlural,
                  hasMore: state.hasMore,
                  loading: state.loadingMore,
                  failed: passes.hasError,
                  onLoadMore: () =>
                      ref.read(myVisitorPassesProvider.notifier).loadMore(),
                ),
                // Keep the last row clear of the FAB.
                const SizedBox(height: 56),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PassCard extends ConsumerStatefulWidget {
  const _PassCard({required this.pass});

  final VisitorPass pass;

  @override
  ConsumerState<_PassCard> createState() => _PassCardState();
}

class _PassCardState extends ConsumerState<_PassCard> {
  bool _busy = false;

  Future<void> _cancel() async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.visitorPassCancelConfirmTitle),
        content: Text(l10n.visitorPassCancelConfirmBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.visitorPassKeepButton)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.danger),
            child: Text(l10n.visitorPassCancelButton),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(visitorPassesRepositoryProvider).cancel(widget.pass.id);
      if (!mounted) return;
      ref.invalidate(myVisitorPassesProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.visitorPassCancelledSnackbar)),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
                const SizedBox(height: 8),
                if (_busy)
                  const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                else
                  OutlinedButton(
                      onPressed: _cancel, child: Text(l10n.commonCancel)),
              ],
            ],
          ),
        ),
        Divider(height: 0.5, indent: 16, color: colors.divider),
      ],
    );
  }
}
