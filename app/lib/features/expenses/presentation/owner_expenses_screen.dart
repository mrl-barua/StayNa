import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/router/role_shell.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/swipe_actions.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../rooms/application/rooms_providers.dart';
import '../application/expenses_providers.dart';
import '../data/expenses_repository.dart';
import '../domain/models.dart';

/// Owner's per-house expense log: category chip, amount, date, note preview.
/// On an archived house everything is read-only (mutations hidden; the
/// server 409s them anyway), mirroring OwnerBillTemplatesScreen.
class OwnerExpensesScreen extends ConsumerStatefulWidget {
  const OwnerExpensesScreen({required this.houseId, super.key});

  final String houseId;

  @override
  ConsumerState<OwnerExpensesScreen> createState() =>
      _OwnerExpensesScreenState();
}

class _OwnerExpensesScreenState extends ConsumerState<OwnerExpensesScreen> {
  ExpenseCategory? _category;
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
    if (position.pixels >= position.maxScrollExtent - 240) {
      ref
          .read(houseExpensesProvider(widget.houseId, category: _category)
              .notifier)
          .loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final provider =
        houseExpensesProvider(widget.houseId, category: _category);
    final expenses = ref.watch(provider);
    final archived = ref
            .watch(roomsOverviewProvider)
            .valueOrNull
            ?.where((g) => g.house.id == widget.houseId)
            .firstOrNull
            ?.house
            .isArchived ??
        false;

    void add() =>
        context.push('/o/rooms/house/${widget.houseId}/expenses/new');

    return ShellAddAction(
      label: l10n.expensesAddButton,
      onPressed: archived ? null : add,
      child: Scaffold(
        appBar: AppTopBar(title: l10n.expensesTitle),
        body: expenses.when(
          skipError: true,
          loading: () => const SkeletonList(),
          error: (e, _) => ErrorRetryView(
            error: e,
            onRetry: () => ref.invalidate(provider),
          ),
          data: (state) {
            final filter = _CategoryFilterBar(
              selected: _category,
              onChanged: (c) => setState(() => _category = c),
            );
            if (state.items.isEmpty) {
              return Column(
                children: [
                  filter,
                  Expanded(
                    child: RefreshableEmpty(
                      onRefresh: () => ref.refresh(provider.future),
                      child: EmptyStateView(
                        title: l10n.expensesEmptyTitle,
                        message: archived
                            ? l10n.expensesEmptyArchivedMessage
                            : l10n.expensesEmptyMessage,
                      ),
                    ),
                  ),
                ],
              );
            }
            return RefreshIndicator(
              onRefresh: () => ref.refresh(provider.future),
              child: SwipeActionsGroup(
                child: ListView(
                  controller: _controller,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(bottom: navBarInset(context)),
                  children: [
                    filter,
                    // A total is only honest once every page is loaded.
                    if (!state.hasMore)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Insets.lg,
                          Insets.md,
                          Insets.lg,
                          0,
                        ),
                        child: HeroCard(
                          label: l10n.expensesTotalLabel,
                          amount: formatPeso(
                            state.items.fold<double>(
                              0,
                              (sum, e) => sum + e.amount,
                            ),
                          ),
                          note: l10n.expensesTotalNote(
                            state.items.length.toString(),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Insets.lg,
                        Insets.md,
                        Insets.lg,
                        0,
                      ),
                      child: AppCard(
                        padding:
                            const EdgeInsets.symmetric(vertical: Insets.sm),
                        child: Column(
                          children: [
                            for (final expense in state.items)
                              _ExpenseTile(
                                expense: expense,
                                houseId: widget.houseId,
                                archived: archived,
                              ),
                          ],
                        ),
                      ),
                    ),
                    LoadMoreFooter(
                      noun: l10n.expensesNounPlural,
                      hasMore: state.hasMore,
                      loading: state.loadingMore,
                      failed: expenses.hasError,
                      onLoadMore: () =>
                          ref.read(provider.notifier).loadMore(),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CategoryFilterBar extends StatelessWidget {
  const _CategoryFilterBar({required this.selected, required this.onChanged});

  final ExpenseCategory? selected;
  final ValueChanged<ExpenseCategory?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FilterPills<ExpenseCategory?>(
          options: {
            null: l10n.expensesAllFilterChip,
            for (final c in ExpenseCategory.values) c: c.label(l10n),
          },
          selected: selected,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _ExpenseTile extends ConsumerStatefulWidget {
  const _ExpenseTile({
    required this.expense,
    required this.houseId,
    required this.archived,
  });

  final Expense expense;
  final String houseId;
  final bool archived;

  @override
  ConsumerState<_ExpenseTile> createState() => _ExpenseTileState();
}

class _ExpenseTileState extends ConsumerState<_ExpenseTile> {
  bool _deleting = false;

  Future<void> _confirmDelete() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.expensesDeleteTitle),
        content: Text(
          l10n.expensesDeleteBody(
            widget.expense.category.label(l10n).toLowerCase(),
            formatPeso(widget.expense.amount),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: AppButtonStyles.dangerFilled(dialogContext),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(expensesRepositoryProvider).delete(widget.expense.id);
      ref.invalidate(houseExpensesProvider);
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.expensesDeletedSnack)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(e, l10n))));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final expense = widget.expense;
    final hasNote = expense.note != null && expense.note!.isNotEmpty;
    void edit() => context.push(
          '/o/rooms/house/${widget.houseId}/expenses/${expense.id}/edit',
          extra: expense,
        );
    final row = ListRow(
      // The note names the expense; without one the category does.
      title: hasNote ? expense.note! : expense.category.label(l10n),
      subtitle: hasNote
          ? '${expense.category.label(l10n)} · ${formatDate(expense.incurredOn)}'
          : formatDate(expense.incurredOn),
      trailing: _deleting
          ? const SizedBox.square(
              dimension: IconSizes.md,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : AmountText(formatPeso(expense.amount)),
      // Tapping opens the edit screen, which also carries Delete — the
      // non-swipe path to both actions.
      onTap: widget.archived ? null : edit,
    );
    if (widget.archived) return row;
    return SwipeActions(
      id: expense.id,
      onEdit: edit,
      onDestructive: _confirmDelete,
      child: row,
    );
  }
}
