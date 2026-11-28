import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/router/role_shell.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/swipe_actions.dart';
import '../../../l10n/l10n.dart';
import '../../rooms/application/rooms_providers.dart';
import '../application/house_rules_providers.dart';
import '../data/house_rules_repository.dart';
import '../domain/models.dart';

/// Owner management of a house's rules: ordered cards with drag-to-reorder
/// (long-press), add/edit via a bottom sheet, delete by swipe or from the
/// edit sheet behind the standard destructive confirm. On an archived house everything is read-only (mutations hidden,
/// matching the house detail screen; the server 409s them anyway).
class OwnerHouseRulesScreen extends ConsumerWidget {
  const OwnerHouseRulesScreen({required this.houseId, super.key});

  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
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

    return ShellAddAction(
      label: l10n.houseRulesAddButton,
      onPressed: archived ? null : () => _showRuleSheet(context, ref, houseId),
      child: Scaffold(
        appBar: AppTopBar(title: l10n.houseRulesTitle),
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
                    title: l10n.houseRulesEmptyTitle,
                    message: archived
                        ? l10n.houseRulesEmptyArchivedBody
                        : l10n.houseRulesEmptyBody,
                  ),
                )
              : _RulesList(houseId: houseId, rules: items, archived: archived),
        ),
        ),
    );
  }
}

/// Confirm-then-delete for a rule; true once it is deleted. Shared by the
/// row's swipe action and the edit sheet's Delete button.
Future<bool> _deleteRule(
  BuildContext context,
  WidgetRef ref,
  String houseId,
  HouseRule rule,
) async {
  final l10n = context.l10n;
  // Captured up front: the edit sheet is gone by the time the snackbar shows.
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.houseRulesDeleteConfirmTitle),
      content: Text(l10n.houseRulesDeleteConfirmBody(rule.title)),
      actions: [
        AppButton(
          label: l10n.commonCancel,
          kind: AppButtonKind.plain,
          onPressed: () => Navigator.pop(ctx, false),
        ),
        AppButton(
          label: l10n.commonDelete,
          kind: AppButtonKind.dangerConfirm,
          onPressed: () => Navigator.pop(ctx, true),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  try {
    await ref.read(houseRulesRepositoryProvider).delete(houseId, rule.id);
    ref.invalidate(houseRulesProvider(houseId));
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.houseRulesDeletedSnackbar)),
    );
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(e, l10n))));
    return false;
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(houseRulesProvider(houseId).future),
      child: SwipeActionsGroup(
        child: ReorderableListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          buildDefaultDragHandles: !archived,
          padding: EdgeInsets.fromLTRB(
            Insets.lg,
            Insets.sm,
            Insets.lg,
            navBarInset(context),
          ),
          itemCount: rules.length,
          onReorderItem: (oldIndex, newIndex) =>
              _reorder(context, ref, oldIndex, newIndex),
          footer: archived
              ? null
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.xs),
                  child: Text(
                    context.l10n.houseRulesSwipeHint,
                    style: text.bodySmall,
                  ),
                ),
          itemBuilder: (context, index) {
            final rule = rules[index];
            void edit() =>
                _showRuleSheet(context, ref, houseId, existing: rule);
            final card = AppCard(
              // Tapping opens the edit sheet, which also carries Delete — the
              // non-swipe path to both actions.
              onTap: archived ? () => _showRuleDetail(context, rule) : edit,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${index + 1}', style: text.titleLarge),
                  Gaps.w16,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rule.title, style: text.titleMedium),
                        Gaps.h4,
                        Text(rule.body, style: text.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            );
            return Padding(
              key: ValueKey(rule.id),
              padding: const EdgeInsets.only(bottom: Insets.md),
              child: archived
                  ? card
                  : ClipRRect(
                      borderRadius: AppRadius.cardAll,
                      child: SwipeActions(
                        id: rule.id,
                        onEdit: edit,
                        onDestructive: () =>
                            _deleteRule(context, ref, houseId, rule),
                        child: card,
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }
}

/// Read-only body view (archived houses, where the edit sheet is hidden).
void _showRuleDetail(BuildContext context, HouseRule rule) {
  final l10n = context.l10n;
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(rule.title),
      content: SingleChildScrollView(child: Text(rule.body)),
      actions: [
        AppButton(
          label: l10n.commonClose,
          kind: AppButtonKind.plain,
          onPressed: () => Navigator.pop(ctx),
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
    final l10n = context.l10n;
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
              widget.existing == null
                  ? l10n.houseRulesAddedSnackbar
                  : l10n.houseRulesUpdatedSnackbar,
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

  Future<void> _delete() async {
    final deleted =
        await _deleteRule(context, ref, widget.houseId, widget.existing!);
    if (deleted && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final editing = widget.existing != null;
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          Insets.lg,
          Insets.sm,
          Insets.lg,
          Insets.xl,
        ),
        children: [
          Text(
            editing ? l10n.houseRulesEditTitle : l10n.houseRulesAddButton,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Gaps.h16,
          LabeledTextField(
            label: l10n.houseRulesTitleFieldLabel,
            controller: _title,
            hint: l10n.houseRulesTitleFieldHint,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return l10n.houseRulesRequiredValidator;
              if (s.length > 120) return l10n.houseRulesMaxLengthError(120);
              return null;
            },
          ),
          Gaps.h16,
          LabeledTextField(
            label: l10n.houseRulesBodyFieldLabel,
            controller: _body,
            hint: l10n.houseRulesBodyFieldHint,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 5,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return l10n.houseRulesRequiredValidator;
              if (s.length > 2000) return l10n.houseRulesMaxLengthError(2000);
              return null;
            },
          ),
          if (_error != null) ...[
            Gaps.h16,
            ErrorBanner(message: _error!),
          ],
          Gaps.h24,
          Row(
            children: [
              if (editing) ...[
                Expanded(
                  child: AppButton(
                    label: l10n.commonDelete,
                    kind: AppButtonKind.danger,
                    large: true,
                    onPressed: _busy ? null : _delete,
                  ),
                ),
                Gaps.w12,
              ],
              Expanded(
                child: AppButton(
                  label: editing
                      ? l10n.profileSaveChanges
                      : l10n.houseRulesAddButton,
                  large: true,
                  busy: _busy,
                  onPressed: _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
