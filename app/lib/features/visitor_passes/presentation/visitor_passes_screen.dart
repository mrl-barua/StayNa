import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/router/role_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/visitor_passes_providers.dart';
import '../data/visitor_passes_repository.dart';
import '../domain/models.dart';
import 'widgets/visitor_pass_widgets.dart';

/// Tenant's visitor passes: newest first, cursor-paginated; the tab bar's
/// add circle requests a new one. A still-pending pass can be withdrawn from
/// its card.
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

    return ShellAddAction(
      label: l10n.visitorPassRequestTitle,
      onPressed: () => context.push('/t/home/visitor-passes/new'),
      child: Scaffold(
        appBar: AppTopBar(title: l10n.visitorPassesTitle),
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
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  Insets.lg,
                  Insets.sm,
                  Insets.lg,
                  navBarInset(context),
                ),
                children: [
                  for (final pass in state.items) ...[
                    _PassCard(pass: pass),
                    Gaps.h12,
                  ],
                  LoadMoreFooter(
                    noun: l10n.visitorPassNounPlural,
                    hasMore: state.hasMore,
                    loading: state.loadingMore,
                    failed: passes.hasError,
                    onLoadMore: () =>
                        ref.read(myVisitorPassesProvider.notifier).loadMore(),
                  ),
                ],
              ),
            );
          },
        ),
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
          AppButton(
            label: l10n.visitorPassKeepButton,
            kind: AppButtonKind.plain,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          AppButton(
            label: l10n.visitorPassCancelButton,
            kind: AppButtonKind.dangerConfirm,
            onPressed: () => Navigator.pop(ctx, true),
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
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formatRelativeDate(l10n, pass.createdAt),
                  style: text.bodySmall,
                ),
              ),
              Gaps.w12,
              visitorPassStatusBadge(context, pass.status),
            ],
          ),
          Gaps.h12,
          Text(pass.visitorName, style: text.titleLarge),
          Gaps.h4,
          Text(
            l10n.visitorPassVisitSummary(
              formatDate(pass.visitDate),
              l10n.visitorPassDurationDays(pass.durationDays),
            ),
            style: text.bodyLarge,
          ),
          if (pass.note != null && pass.note!.isNotEmpty) ...[
            Gaps.h4,
            Text(pass.note!, style: text.bodyMedium),
          ],
          if (pass.status == VisitorPassStatus.denied &&
              pass.decisionNote != null &&
              pass.decisionNote!.isNotEmpty) ...[
            Gaps.h4,
            Text(
              l10n.visitorPassDeniedNotePrefix(pass.decisionNote!),
              style:
                  text.bodyMedium!.copyWith(color: context.colors.danger),
            ),
          ],
          if (pass.isPending) ...[
            Gaps.h16,
            AppButton(
              label: l10n.commonCancel,
              kind: AppButtonKind.danger,
              busy: _busy,
              onPressed: _cancel,
            ),
          ],
        ],
      ),
    );
  }
}
