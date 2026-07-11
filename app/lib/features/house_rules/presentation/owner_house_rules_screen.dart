import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../rooms/application/rooms_providers.dart';
import '../application/house_rules_providers.dart';
import '../data/house_rules_repository.dart';
import '../domain/models.dart';

/// Owner management of a house's rules: ordered list with drag-to-reorder,
/// add/edit via a bottom sheet, delete behind the standard destructive
/// confirm. On an archived house everything is read-only (mutations hidden,
/// matching the house detail screen; the server 409s them anyway).
class OwnerHouseRulesScreen extends ConsumerWidget {
  const OwnerHouseRulesScreen({required this.houseId, super.key});

  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(houseRulesProvider(houseId));
    // Derive the archived flag from the cached rooms overview so a cold deep
    // link stays correct; while it loads, default to editable (server-guarded).
    final archived = ref
            .watch(roomsOverviewProvider)
            .valueOrNull
            ?.where((g) => g.house.id == houseId)
            .firstOrNull
            ?.house
            .isArchived ??
        false;

    return Scaffold(
      appBar: AppBar(title: const Text('House rules')),
      floatingActionButton: archived
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showRuleSheet(context, ref, houseId),
              icon: const Icon(Icons.add),
              label: const Text('Add rule'),
            ),
      body: rules.when(
        loading: () => const SkeletonList(rows: 4),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(houseRulesProvider(houseId)),
        ),
        data: (items) => items.isEmpty
            ? RefreshableEmpty(
                onRefresh: () =>
                    ref.refresh(houseRulesProvider(houseId).future),
                child: EmptyStateView(
                  icon: Icons.gavel_outlined,
                  title: 'No rules yet',
                  message: archived
                      ? 'This house has no rules on record.'
                      : 'Write down your house rules — curfew, visitors, '
                          'noise — so tenants know what applies.',
                ),
              )
            : _RulesList(houseId: houseId, rules: items, archived: archived),
      ),
    );
  }
}

class _RulesList extends ConsumerWidget {
  const _RulesList({
    required this.houseId,
    required this.rules,
    required this.archived,
  });

  final String houseId;
  final List<HouseRule> rules;
  final bool archived;

  Future<void> _reorder(
    BuildContext context,
    WidgetRef ref,
    int oldIndex,
    int newIndex,
  ) async {
    // onReorderItem already normalizes newIndex to the final slot (as if the
    // dragged row were removed first), so no manual adjustment is needed.
    if (newIndex == oldIndex) return;
    final ids = [for (final r in rules) r.id];
    final moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    try {
      await ref.read(houseRulesRepositoryProvider).reorder(houseId, ids);
    } on DioException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e))),
        );
      }
    } finally {
      ref.invalidate(houseRulesProvider(houseId));
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    HouseRule rule,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete rule?'),
        content: Text(
          '"${rule.title}" will be removed for all tenants of this house.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(houseRulesRepositoryProvider).delete(houseId, rule.id);
      ref.invalidate(houseRulesProvider(houseId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rule deleted')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(houseRulesProvider(houseId).future),
      child: ReorderableListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        buildDefaultDragHandles: !archived,
        // Leave room so the FAB never covers the last row's actions.
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: rules.length,
        onReorderItem: (oldIndex, newIndex) =>
            _reorder(context, ref, oldIndex, newIndex),
        itemBuilder: (context, index) {
          final rule = rules[index];
          return ListTile(
            key: ValueKey(rule.id),
            leading: CircleAvatar(
              radius: 14,
              backgroundColor: colors.accent.withValues(alpha: 0.15),
              child: Text(
                '${index + 1}',
                style: Theme.of(context)
                    .textTheme
                    .labelMedium!
                    .copyWith(color: colors.accent),
              ),
            ),
            title: Text(rule.title),
            subtitle: Text(
              rule.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.textSecondary),
            ),
            onTap: archived
                ? () => _showRuleDetail(context, rule)
                : () =>
                    _showRuleSheet(context, ref, houseId, existing: rule),
            trailing: archived
                ? null
                : IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Delete',
                    onPressed: () => _delete(context, ref, rule),
                  ),
          );
        },
      ),
    );
  }
}

/// Read-only body view (archived houses, where the edit sheet is hidden).
void _showRuleDetail(BuildContext context, HouseRule rule) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(rule.title),
      content: SingleChildScrollView(child: Text(rule.body)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

void _showRuleSheet(
  BuildContext context,
  WidgetRef ref,
  String houseId, {
  HouseRule? existing,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => Padding(
      // Keep the sheet above the keyboard.
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _RuleFormSheet(houseId: houseId, existing: existing),
    ),
  );
}

class _RuleFormSheet extends ConsumerStatefulWidget {
  const _RuleFormSheet({required this.houseId, this.existing});

  final String houseId;
  final HouseRule? existing; // null = create

  @override
  ConsumerState<_RuleFormSheet> createState() => _RuleFormSheetState();
}

class _RuleFormSheetState extends ConsumerState<_RuleFormSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title =
      TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _body =
      TextEditingController(text: widget.existing?.body ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(houseRulesRepositoryProvider);
    final title = _title.text.trim();
    final body = _body.text.trim();
    try {
      if (widget.existing == null) {
        await repo.create(widget.houseId, title: title, body: body);
      } else {
        await repo.update(
          widget.houseId,
          widget.existing!.id,
          title: title,
          body: body,
        );
      }
      ref.invalidate(houseRulesProvider(widget.houseId));
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.existing == null ? 'Rule added' : 'Rule updated',
            ),
          ),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() => _error = apiErrorMessage(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          Text(
            editing ? 'Edit rule' : 'Add rule',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          LabeledTextField(
            label: 'Title',
            controller: _title,
            hint: 'e.g. Quiet hours',
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return 'Required';
              if (s.length > 120) return 'Keep it under 120 characters';
              return null;
            },
          ),
          const SizedBox(height: 16),
          LabeledTextField(
            label: 'Rule',
            controller: _body,
            hint: 'e.g. No loud music or noise from 10 PM to 6 AM.',
            textCapitalization: TextCapitalization.sentences,
            maxLines: 5,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return 'Required';
              if (s.length > 2000) return 'Keep it under 2000 characters';
              return null;
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            ErrorBanner(message: _error!),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(editing ? 'Save changes' : 'Add rule'),
          ),
        ],
      ),
    );
  }
}
