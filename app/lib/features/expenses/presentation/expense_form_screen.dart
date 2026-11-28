import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/expenses_providers.dart';
import '../data/expenses_repository.dart';
import '../domain/models.dart';

/// Create/edit a house expense: amount, category, date incurred, optional note.
class ExpenseFormScreen extends ConsumerWidget {
  const ExpenseFormScreen({
    required this.houseId,
    this.existing,
    super.key,
  });

  final String houseId;
  final Expense? existing; // null = create

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (existing != null) {
      return _ExpenseForm(houseId: houseId, existing: existing);
    }
    // The edit route opened by URL carries no expense (the router only passes
    // `extra`), so resolve it from the id — otherwise it would silently turn
    // into a create form and save a duplicate.
    final id = GoRouterState.of(context).pathParameters['expenseId'];
    if (id == null) return _ExpenseForm(houseId: houseId);
    final l10n = context.l10n;
    Widget shell(Widget body) => Scaffold(
          appBar: AppTopBar(title: l10n.expensesEditTitle, close: true),
          body: body,
        );
    // shortcut: looks only in the loaded pages of the house list (there is no
    // get-by-id endpoint), so an older expense opened by URL reads "not
    // found"; add a fetch-by-id if deep links to expenses become a feature.
    return ref.watch(houseExpensesProvider(houseId)).when(
          loading: () => shell(const SkeletonList(rows: 4)),
          error: (e, _) => shell(
            ErrorRetryView(
              error: e,
              onRetry: () => ref.invalidate(houseExpensesProvider(houseId)),
            ),
          ),
          data: (state) {
            final expense = state.items.where((e) => e.id == id).firstOrNull;
            return expense == null
                ? shell(
                    EmptyStateView(
                      title: l10n.expensesNotFoundTitle,
                      message: l10n.expensesNotFoundMessage,
                    ),
                  )
                : _ExpenseForm(houseId: houseId, existing: expense);
          },
        );
  }
}

class _ExpenseForm extends ConsumerStatefulWidget {
  const _ExpenseForm({required this.houseId, this.existing});

  final String houseId;
  final Expense? existing;

  @override
  ConsumerState<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends ConsumerState<_ExpenseForm> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.existing == null ? '' : _money(widget.existing!.amount),
  );
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late ExpenseCategory _category =
      widget.existing?.category ?? ExpenseCategory.repairs;
  late DateTime _incurredOn =
      DateUtils.dateOnly(widget.existing?.incurredOn ?? DateTime.now());

  /// Matches the backend's maxDecimalPlaces: 2 validation.
  static final _amountPattern = RegExp(r'^\d+(\.\d{1,2})?$');

  bool _saving = false;
  String? _error;

  bool get _editing => widget.existing != null;

  String _money(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(2);

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _incurredOn,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _incurredOn = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(expensesRepositoryProvider);
    try {
      if (_editing) {
        await repo.update(
          widget.existing!.id,
          category: _category,
          amount: parseAmount(_amount.text)!,
          incurredOn: _incurredOn,
          note: _note.text.trim(),
        );
      } else {
        await repo.create(
          widget.houseId,
          category: _category,
          amount: parseAmount(_amount.text)!,
          incurredOn: _incurredOn,
          note: _note.text.trim(),
        );
      }
      ref.invalidate(houseExpensesProvider);
      if (mounted) {
        final l10n = context.l10n;
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_editing
                ? l10n.expensesUpdatedSnack
                : l10n.expensesAddedSnack),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e, context.l10n);
        });
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  /// The same confirm-then-delete as the list's swipe action — the non-swipe
  /// path to deleting an expense.
  Future<void> _confirmDelete() async {
    final l10n = context.l10n;
    final expense = widget.existing!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.expensesDeleteTitle),
        content: Text(
          l10n.expensesDeleteBody(
            expense.category.label(l10n).toLowerCase(),
            formatPeso(expense.amount),
          ),
        ),
        actions: [
          AppButton(
            label: l10n.commonCancel,
            kind: AppButtonKind.plain,
            onPressed: () => Navigator.pop(dialogContext, false),
          ),
          AppButton(
            label: l10n.commonDelete,
            kind: AppButtonKind.dangerConfirm,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    // Captured before the pop: this screen is gone when the snackbar shows.
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(expensesRepositoryProvider).delete(expense.id);
      ref.invalidate(houseExpensesProvider);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.expensesDeletedSnack)),
      );
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e, l10n);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppTopBar(
        title: _editing ? l10n.expensesEditTitle : l10n.expensesNewTitle,
        close: true,
      ),
      bottomNavigationBar: BottomActions(
        children: [
          if (_editing)
            AppButton(
              label: l10n.commonDelete,
              kind: AppButtonKind.danger,
              large: true,
              onPressed: _saving ? null : _confirmDelete,
            ),
          AppButton(
            label: _editing ? l10n.profileSaveChanges : l10n.expensesAddButton,
            large: true,
            busy: _saving,
            onPressed: _save,
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            Insets.lg,
            Insets.sm,
            Insets.lg,
            navBarInset(context),
          ),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledTextField(
                  label: l10n.expensesAmountLabel,
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  validator: (v) {
                    final text = normalizeAmountText(v ?? '');
                    final n = double.tryParse(text);
                    if (n == null || n <= 0 || !_amountPattern.hasMatch(text)) {
                      return l10n.expensesAmountInvalid;
                    }
                    return null;
                  },
                ),
                Gaps.h16,
                _FieldLabel(l10n.expensesCategoryLabel),
                FilterPills<ExpenseCategory>(
                  options: {
                    for (final c in ExpenseCategory.values) c: c.label(l10n),
                  },
                  selected: _category,
                  onChanged: (c) => setState(() => _category = c),
                ),
                Gaps.h16,
                _FieldLabel(l10n.expensesDateIncurredLabel),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: AppRadius.pill,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      suffixIcon:
                          Icon(Icons.event_outlined, size: IconSizes.md),
                    ),
                    child: Text(
                      formatDate(_incurredOn),
                      style: text.bodyLarge,
                    ),
                  ),
                ),
                Gaps.h16,
                LabeledTextField(
                  label: l10n.expensesNoteLabel,
                  controller: _note,
                  hint: l10n.expensesNoteHint,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (s.length > 500) return l10n.expensesNoteTooLong;
                    return null;
                  },
                ),
                if (_error != null) ...[
                  Gaps.h16,
                  ErrorBanner(message: _error!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Field label matching LabeledTextField's: 14/600, above the control.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: Insets.xs, bottom: Insets.sm),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}
