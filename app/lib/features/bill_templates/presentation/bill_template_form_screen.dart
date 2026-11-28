import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/bill_templates_providers.dart';
import '../data/bill_templates_repository.dart';
import '../domain/models.dart';
import 'owner_bill_templates_screen.dart';

/// Create/edit a recurring charge template. Scope (whole house vs a single
/// tenancy) can only be chosen at creation — the update endpoint has no
/// tenancyId field, so an existing template's scope is shown read-only.
class BillTemplateFormScreen extends ConsumerWidget {
  const BillTemplateFormScreen({
    required this.houseId,
    this.existing,
    super.key,
  });

  final String houseId;
  final BillTemplate? existing; // null = create

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (existing != null) {
      return _BillTemplateForm(houseId: houseId, existing: existing);
    }
    // The edit route opened by URL carries no template (the router only
    // passes `extra`), so resolve it from the id — otherwise it would
    // silently turn into a create form and save a duplicate.
    final id = GoRouterState.of(context).pathParameters['templateId'];
    if (id == null) return _BillTemplateForm(houseId: houseId);
    final l10n = context.l10n;
    Widget shell(Widget body) => Scaffold(
      appBar: AppTopBar(title: l10n.billTemplatesEditTitle, close: true),
      body: body,
    );
    return ref
        .watch(houseBillTemplatesProvider(houseId))
        .when(
          loading: () => shell(const SkeletonList(rows: 4)),
          error: (e, _) => shell(
            ErrorRetryView(
              error: e,
              onRetry: () =>
                  ref.invalidate(houseBillTemplatesProvider(houseId)),
            ),
          ),
          data: (items) {
            final template = items.where((t) => t.id == id).firstOrNull;
            return template == null
                ? shell(
                    EmptyStateView(
                      title: l10n.billTemplatesNotFoundTitle,
                      message: l10n.billTemplatesNotFoundMessage,
                    ),
                  )
                : _BillTemplateForm(houseId: houseId, existing: template);
          },
        );
  }
}

class _BillTemplateForm extends ConsumerStatefulWidget {
  const _BillTemplateForm({required this.houseId, this.existing});

  final String houseId;
  final BillTemplate? existing;

  @override
  ConsumerState<_BillTemplateForm> createState() => _BillTemplateFormState();
}

class _BillTemplateFormState extends ConsumerState<_BillTemplateForm> {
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

  Future<void> _toggleActive() async {
    final done = await toggleBillTemplateActive(
      context,
      ref,
      widget.houseId,
      widget.existing!,
    );
    if (done && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppTopBar(
        title:
            _editing ? l10n.billTemplatesEditTitle : l10n.billTemplatesNewTitle,
        close: true,
      ),
      bottomNavigationBar: BottomActions(
        children: [
          if (_editing)
            AppButton(
              label: widget.existing!.active
                  ? l10n.billTemplatesDeactivateAction
                  : l10n.billTemplatesReactivateAction,
              kind: widget.existing!.active
                  ? AppButtonKind.danger
                  : AppButtonKind.plain,
              large: true,
              onPressed: _saving ? null : _toggleActive,
            ),
          AppButton(
            label: _editing
                ? l10n.billTemplatesSaveChanges
                : l10n.billTemplatesAddAction,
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
                _FieldLabel(l10n.billTemplatesScopeLabel),
                if (_editing)
                  Padding(
                    padding: const EdgeInsets.only(left: Insets.xs),
                    child: Text(
                      widget.existing!.isHouseWide
                          ? l10n.billTemplatesWholeHouseDesc
                          : l10n.billTemplatesSingleTenantFixedDesc,
                      style: text.bodyMedium,
                    ),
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
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedControl<bool>(
          segments: {
            true: l10n.billTemplatesWholeHouse,
            false: l10n.billTemplatesSingleTenant,
          },
          selected: houseWide,
          onChanged: onHouseWideChanged,
        ),
        Gaps.h8,
        Padding(
          padding: const EdgeInsets.only(left: Insets.xs),
          child: Text(
            houseWide
                ? l10n.billTemplatesWholeHouseHint
                : l10n.billTemplatesSingleTenantHint,
            style: text.bodySmall,
          ),
        ),
        if (!houseWide) ...[
          Gaps.h16,
          ref
              .watch(houseActiveTenanciesProvider(houseId))
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text(
                  apiErrorMessage(e),
                  style: text.bodyMedium!.copyWith(
                    color: context.colors.danger,
                  ),
                ),
                data: (tenancies) => tenancies.isEmpty
                    ? Text(
                        l10n.billTemplatesNoActiveTenants,
                        style: text.bodyMedium,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _FieldLabel(l10n.billTemplatesTenantLabel),
                          DropdownButtonFormField<String>(
                            initialValue: selectedTenancyId,
                            isExpanded: true,
                            borderRadius: AppRadius.controlAll,
                            items: [
                              for (final t in tenancies)
                                DropdownMenuItem(
                                  value: t.id,
                                  child: Text(t.label),
                                ),
                            ],
                            onChanged: onTenancyChanged,
                          ),
                        ],
                      ),
              ),
        ],
      ],
    );
  }
}
