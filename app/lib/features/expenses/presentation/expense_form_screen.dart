import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../l10n/l10n.dart';
import '../application/expenses_providers.dart';
import '../data/expenses_repository.dart';
import '../domain/models.dart';

/// Create/edit a house expense: amount, category, date incurred, optional note.
class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen({
    required this.houseId,
    this.existing,
    super.key,
  });

  final String houseId;
  final Expense? existing; // null = create

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? l10n.expensesEditTitle : l10n.expensesNewTitle),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: Insets.card,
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
                Text(l10n.expensesCategoryLabel,
                    style: Theme.of(context).textTheme.labelMedium),
                Gaps.h8,
                DropdownButtonFormField<ExpenseCategory>(
                  initialValue: _category,
                  items: [
                    for (final c in ExpenseCategory.values)
                      DropdownMenuItem(value: c, child: Text(c.label(l10n))),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? _category),
                ),
                Gaps.h16,
                Text(l10n.expensesDateIncurredLabel,
                    style: Theme.of(context).textTheme.labelMedium),
                Gaps.h8,
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(8),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      suffixIcon: Icon(Icons.event_outlined),
                    ),
                    child: Text(
                      formatDate(_incurredOn),
                      style: Theme.of(context).textTheme.bodyLarge,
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
                Gaps.h24,
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_editing
                          ? l10n.profileSaveChanges
                          : l10n.expensesAddButton),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
