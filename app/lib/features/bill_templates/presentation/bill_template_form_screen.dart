import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../application/bill_templates_providers.dart';
import '../data/bill_templates_repository.dart';
import '../domain/models.dart';

/// Create/edit a recurring charge template. Scope (whole house vs a single
/// tenancy) can only be chosen at creation — the update endpoint has no
/// tenancyId field, so an existing template's scope is shown read-only.
class BillTemplateFormScreen extends ConsumerStatefulWidget {
  const BillTemplateFormScreen({
    required this.houseId,
    this.existing,
    super.key,
  });

  final String houseId;
  final BillTemplate? existing; // null = create

  @override
  ConsumerState<BillTemplateFormScreen> createState() =>
      _BillTemplateFormScreenState();
}

class _BillTemplateFormScreenState
    extends ConsumerState<BillTemplateFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _description = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late final _amount = TextEditingController(
    text: widget.existing == null ? '' : _money(widget.existing!.amount),
  );
  late final _dueDay = TextEditingController(
    text: widget.existing?.dueDay.toString() ?? '5',
  );

  /// Matches the backend's maxDecimalPlaces: 2 validation.
  static final _amountPattern = RegExp(r'^\d+(\.\d{1,2})?$');

  bool _houseWide = true;
  String? _selectedTenancyId;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.existing != null;

  String _money(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(2);

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    _dueDay.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    if (!_houseWide && _selectedTenancyId == null) {
      setState(() => _error = 'Choose a tenant for this template');
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(billTemplatesRepositoryProvider);
    try {
      if (_editing) {
        await repo.update(
          widget.existing!.id,
          description: _description.text.trim(),
          amount: parseAmount(_amount.text)!,
          dueDay: int.parse(_dueDay.text.trim()),
        );
      } else {
        await repo.create(
          widget.houseId,
          description: _description.text.trim(),
          amount: parseAmount(_amount.text)!,
          dueDay: int.parse(_dueDay.text.trim()),
          tenancyId: _houseWide ? null : _selectedTenancyId,
        );
      }
      ref.invalidate(houseBillTemplatesProvider(widget.houseId));
      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_editing ? 'Template updated' : 'Template added'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e);
        });
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _editing ? 'Edit recurring charge' : 'New recurring charge',
        ),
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
                  label: 'Name',
                  controller: _description,
                  hint: 'e.g. Electricity',
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (s.isEmpty) return 'Required';
                    if (s.length > 200) return 'Keep it under 200 characters';
                    return null;
                  },
                ),
                Gaps.h16,
                LabeledTextField(
                  label: 'Amount (₱)',
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  validator: (v) {
                    final text = normalizeAmountText(v ?? '');
                    final n = double.tryParse(text);
                    if (n == null || n <= 0 || !_amountPattern.hasMatch(text)) {
                      return 'Enter a valid amount';
                    }
                    return null;
                  },
                ),
                Gaps.h16,
                LabeledTextField(
                  label: 'Due day',
                  controller: _dueDay,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  helper:
                      'Day of the month the generated bill falls due (1–28)',
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null || n < 1 || n > 28) {
                      return 'Enter a day from 1 to 28';
                    }
                    return null;
                  },
                ),
                Gaps.h24,
                Text('Scope', style: Theme.of(context).textTheme.labelMedium),
                Gaps.h8,
                if (_editing)
                  Text(
                    widget.existing!.isHouseWide
                        ? 'Whole house — bills every active tenant each period.'
                        : 'A single tenant — fixed at creation, cannot be changed.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  )
                else
                  _ScopePicker(
                    houseId: widget.houseId,
                    houseWide: _houseWide,
                    selectedTenancyId: _selectedTenancyId,
                    onHouseWideChanged: (v) => setState(() {
                      _houseWide = v;
                      if (v) _selectedTenancyId = null;
                    }),
                    onTenancyChanged: (id) =>
                        setState(() => _selectedTenancyId = id),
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
                      : Text(_editing ? 'Save changes' : 'Add template'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScopePicker extends ConsumerWidget {
  const _ScopePicker({
    required this.houseId,
    required this.houseWide,
    required this.selectedTenancyId,
    required this.onHouseWideChanged,
    required this.onTenancyChanged,
  });

  final String houseId;
  final bool houseWide;
  final String? selectedTenancyId;
  final ValueChanged<bool> onHouseWideChanged;
  final ValueChanged<String?> onTenancyChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RadioGroup<bool>(
          groupValue: houseWide,
          onChanged: (v) => onHouseWideChanged(v ?? true),
          child: const Column(
            children: [
              RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                value: true,
                title: Text('Whole house'),
                subtitle: Text('Bills every active tenant each period.'),
              ),
              RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                value: false,
                title: Text('Single tenant'),
                subtitle: Text('Bills only the tenant you pick below.'),
              ),
            ],
          ),
        ),
        if (!houseWide) ...[
          Gaps.h8,
          ref
              .watch(houseActiveTenanciesProvider(houseId))
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text(
                  apiErrorMessage(e),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                data: (tenancies) => tenancies.isEmpty
                    ? const Text('No active tenants in this house.')
                    : DropdownButtonFormField<String>(
                        initialValue: selectedTenancyId,
                        decoration: const InputDecoration(labelText: 'Tenant'),
                        items: [
                          for (final t in tenancies)
                            DropdownMenuItem(value: t.id, child: Text(t.label)),
                        ],
                        onChanged: onTenancyChanged,
                      ),
              ),
        ],
      ],
    );
  }
}
