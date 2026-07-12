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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.expensesTitle)),
      floatingActionButton: archived
          ? null
          : FloatingActionButton.extended(
              onPressed: () =>
                  context.push('/o/rooms/house/${widget.houseId}/expenses/new'),
              icon: const Icon(Icons.add),
              label: Text(l10n.expensesAddButton),
            ),
      body: Column(
        children: [
          _CategoryFilterBar(
            selected: _category,
            onChanged: (c) => setState(() => _category = c),
          ),
          Expanded(
            child: expenses.when(
              skipError: true,
              loading: () => const SkeletonList(),
              error: (e, _) => ErrorRetryView(
                error: e,
                onRetry: () => ref.invalidate(provider),
              ),
              data: (state) {
                if (state.items.isEmpty) {
                  return RefreshableEmpty(
                    onRefresh: () => ref.refresh(provider.future),
                    child: EmptyStateView(
                      icon: Icons.receipt_outlined,
                      title: l10n.expensesEmptyTitle,
                      message: archived
                          ? l10n.expensesEmptyArchivedMessage
                          : l10n.expensesEmptyMessage,
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(provider.future),
                  child: ListView.separated(
                    controller: _controller,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: state.items.length + 1,
                    separatorBuilder: (_, index) => index < state.items.length
                        ? Divider(
                            height: 0.5,
                            indent: 16,
                            color: context.colors.divider,
                          )
                        : const SizedBox.shrink(),
                    itemBuilder: (context, index) {
                      if (index == state.items.length) {
                        return LoadMoreFooter(
                          noun: l10n.expensesNounPlural,
                          hasMore: state.hasMore,
                          loading: state.loadingMore,
                          failed: expenses.hasError,
                          onLoadMore: () => ref
                              .read(provider.notifier)
                              .loadMore(),
                        );
                      }
                      return _ExpenseTile(
                        expense: state.items[index],
                        houseId: widget.houseId,
                        archived: archived,
                      );
                    },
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

class _CategoryFilterBar extends StatelessWidget {
  const _CategoryFilterBar({required this.selected, required this.onChanged});

  final ExpenseCategory? selected;
  final ValueChanged<ExpenseCategory?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: Text(l10n.expensesAllFilterChip),
            selected: selected == null,
            onSelected: (_) => onChanged(null),
          ),
          for (final c in ExpenseCategory.values)
            ChoiceChip(
              label: Text(c.label(l10n)),
              selected: selected == c,
              onSelected: (_) => onChanged(c),
            ),
        ],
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
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: dialogContext.colors.danger,
            ),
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
    final colors = context.colors;
    final expense = widget.expense;
    final hasNote = expense.note != null && expense.note!.isNotEmpty;
    return ListTile(
      title: Row(
        children: [
          Chip(
            label: Text(expense.category.label(l10n)),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          const SizedBox(width: 8),
          Text(formatPeso(expense.amount)),
        ],
      ),
      subtitle: Text(
        hasNote
            ? '${formatDate(expense.incurredOn)} · ${expense.note}'
            : formatDate(expense.incurredOn),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.textSecondary),
      ),
      trailing: widget.archived
          ? null
          : _deleting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.commonDelete,
                  onPressed: _confirmDelete,
                ),
      onTap: widget.archived
          ? null
          : () => context.push(
                '/o/rooms/house/${widget.houseId}/expenses/${expense.id}/edit',
                extra: expense,
              ),
    );
  }
}
