import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';
import 'widgets/invite_code_dialog.dart';

/// Add a tenant to a room (issues an invite code) or edit an existing tenancy.
class TenantFormScreen extends ConsumerStatefulWidget {
  const TenantFormScreen({
    super.key,
    required this.roomId,
    this.room,
    this.existing,
  });

  final String roomId;
  final RoomSummary? room;
  final Tenancy? existing;

  @override
  ConsumerState<TenantFormScreen> createState() => _TenantFormScreenState();
}

class _TenantFormScreenState extends ConsumerState<TenantFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.tenantName);
  late final _rent = TextEditingController(
      text: _money(widget.existing?.monthlyRent ?? widget.room?.monthlyRate));
  late final _dueDay = TextEditingController(
      text: widget.existing?.dueDay.toString() ?? '5');
  late final _deposit =
      TextEditingController(text: _money(widget.existing?.depositHeld));
  late final _advance =
      TextEditingController(text: _money(widget.existing?.advanceHeld));
  late DateTime _moveIn = widget.existing?.moveIn ?? DateTime.now();
  bool _saving = false;
  String? _error;

  static String? _money(double? value) {
    if (value == null) return null;
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : '$value';
  }

  @override
  void dispose() {
    _name.dispose();
    _rent.dispose();
    _dueDay.dispose();
    _deposit.dispose();
    _advance.dispose();
    super.dispose();
  }

  Future<void> _pickMoveIn() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _moveIn,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _moveIn = picked);
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repository = ref.read(roomsRepositoryProvider);
      if (widget.existing == null) {
        final tenancy = await repository.createTenancy(
          widget.roomId,
          tenantName: _name.text.trim(),
          monthlyRent: parseAmount(_rent.text)!,
          dueDay: int.parse(_dueDay.text.trim()),
          moveIn: _moveIn,
          depositHeld: parseAmount(_deposit.text),
          advanceHeld: parseAmount(_advance.text),
        );
        ref.invalidate(roomDetailProvider(widget.roomId));
        ref.invalidate(roomsOverviewProvider);
        if (!mounted) return;
        if (tenancy.activeInvite != null) {
          await showInviteCodeDialog(
            context,
            tenantName: tenancy.tenantName,
            invite: tenancy.activeInvite!,
          );
        }
        if (mounted) context.pop();
      } else {
        await repository.updateTenancy(
          widget.existing!.id,
          tenantName: _name.text.trim(),
          monthlyRent: parseAmount(_rent.text)!,
          dueDay: int.parse(_dueDay.text.trim()),
          depositHeld:
              _heldAmountForPatch(_deposit, widget.existing!.depositHeld),
          advanceHeld:
              _heldAmountForPatch(_advance, widget.existing!.advanceHeld),
        );
        ref.invalidate(roomDetailProvider(widget.roomId));
        if (mounted) context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  String? _validateAmount(String? v, {required bool allowEmpty}) {
    final text = normalizeAmountText(v ?? '');
    if (text.isEmpty) return allowEmpty ? null : 'Amount is required';
    final n = double.tryParse(text);
    if (n == null || n < 0) return 'Enter a valid amount';
    if (!allowEmpty && n <= 0) return 'Enter a valid amount';
    return null;
  }

  /// Deposit/advance value for the PATCH. The API keeps keys that are absent
  /// from the body unchanged, so an emptied field must send an explicit 0 to
  /// clear a previously held amount — returning null (omit) only when there
  /// was nothing to clear.
  static double? _heldAmountForPatch(
    TextEditingController controller,
    double previous,
  ) {
    final parsed = parseAmount(controller.text);
    if (parsed != null) return parsed;
    return previous != 0 ? 0 : null;
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit tenant' : 'Add tenant')),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + navBarInset(context)),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledTextField(
                  label: 'Tenant name',
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Name is required' : null,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Monthly rent (₱)',
                  controller: _rent,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  validator: (v) => _validateAmount(v, allowEmpty: false),
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Rent due day',
                  controller: _dueDay,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  helper: 'Day of the month (1–28)',
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null || n < 1 || n > 28) {
                      return 'Enter a day from 1 to 28';
                    }
                    return null;
                  },
                ),
                if (!isEdit) ...[
                  const SizedBox(height: 16),
                  Text('Move-in date',
                      style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      alignment: Alignment.centerLeft,
                      side: BorderSide(color: context.colors.divider),
                      foregroundColor: context.colors.textPrimary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(formatDate(_moveIn)),
                    onPressed: _pickMoveIn,
                  ),
                ],
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Deposit held (₱, optional)',
                  controller: _deposit,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  helper: 'Leave 0 if none',
                  validator: (v) => _validateAmount(v, allowEmpty: true),
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Advance held (₱, optional)',
                  controller: _advance,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  helper: 'Leave 0 if none',
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) => _validateAmount(v, allowEmpty: true),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .copyWith(color: context.colors.danger),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Text(isEdit ? 'Save changes' : 'Add tenant'),
                ),
                if (!isEdit) ...[
                  const SizedBox(height: 12),
                  Text(
                    'An invite code will be generated for the tenant to '
                    'create their account.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
