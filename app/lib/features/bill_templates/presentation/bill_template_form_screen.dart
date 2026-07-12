import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../l10n/l10n.dart';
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
      setState(() => _error = context.l10n.billTemplatesChooseTenantError);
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
        final l10n = context.l10n;
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_editing
                ? l10n.billTemplatesUpdatedSnack
                : l10n.billTemplatesAddedSnack),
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
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _editing ? l10n.billTemplatesEditTitle : l10n.billTemplatesNewTitle,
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
                  label: l10n.fieldNameLabel,
                  controller: _description,
                  hint: l10n.billTemplatesNameHint,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (s.isEmpty) return l10n.billTemplatesFieldRequired;
                    if (s.length > 200) return l10n.billTemplatesNameTooLong;
                    return null;
                  },
                ),
                Gaps.h16,
                LabeledTextField(
                  label: l10n.billTemplatesAmountLabel,
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  validator: (v) {
                    final text = normalizeAmountText(v ?? '');
                    final n = double.tryParse(text);
                    if (n == null || n <= 0 || !_amountPattern.hasMatch(text)) {
                      return l10n.billTemplatesInvalidAmount;
                    }
                    return null;
                  },
                ),
                Gaps.h16,
                LabeledTextField(
                  label: l10n.billTemplatesDueDayLabel,
                  controller: _dueDay,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  helper: l10n.billTemplatesDueDayHelper,
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null || n < 1 || n > 28) {
                      return l10n.billTemplatesDueDayInvalid;
                    }
                    return null;
                  },
                ),
                Gaps.h24,
                Text(l10n.billTemplatesScopeLabel,
                    style: Theme.of(context).textTheme.labelMedium),
                Gaps.h8,
                if (_editing)
                  Text(
                    widget.existing!.isHouseWide
                        ? l10n.billTemplatesWholeHouseDesc
                        : l10n.billTemplatesSingleTenantFixedDesc,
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
                      : Text(_editing
                          ? l10n.billTemplatesSaveChanges
                          : l10n.billTemplatesAddAction),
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
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RadioGroup<bool>(
          groupValue: houseWide,
          onChanged: (v) => onHouseWideChanged(v ?? true),
          child: Column(
            children: [
              RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                value: true,
                title: Text(l10n.billTemplatesWholeHouse),
                subtitle: Text(l10n.billTemplatesWholeHouseHint),
              ),
              RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                value: false,
                title: Text(l10n.billTemplatesSingleTenant),
                subtitle: Text(l10n.billTemplatesSingleTenantHint),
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
                    ? Text(l10n.billTemplatesNoActiveTenants)
                    : DropdownButtonFormField<String>(
                        initialValue: selectedTenancyId,
                        decoration: InputDecoration(
                            labelText: l10n.billTemplatesTenantLabel),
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
