import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../application/bills_providers.dart';
import '../data/bills_repository.dart';

/// Owner adds a one-off EXTRA charge (electricity, water, penalty, ...) to a
/// tenancy. The server rejects archived tenancies and locked rooms; those
/// errors surface in the inline error text.
class AddChargeScreen extends ConsumerStatefulWidget {
  const AddChargeScreen({super.key, required this.tenancyId});

  final String tenancyId;

  @override
  ConsumerState<AddChargeScreen> createState() => _AddChargeScreenState();
}

class _AddChargeScreenState extends ConsumerState<AddChargeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _amount = TextEditingController();
  DateTime _dueDate = DateUtils.dateOnly(DateTime.now());
  bool _saving = false;
  String? _error;

  /// Matches the backend's maxDecimalPlaces: 2 validation.
  static final _amountPattern = RegExp(r'^\d+(\.\d{1,2})?$');

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today.add(const Duration(days: 730)),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(billsRepositoryProvider).createCharge(
            widget.tenancyId,
            description: _description.text.trim(),
            amount: parseAmount(_amount.text)!,
            dueDate: _dueDate,
          );
      ref.invalidate(tenancyBillsProvider(widget.tenancyId));
      ref.invalidate(ownerBillsProvider);
      ref.invalidate(dashboardSummaryProvider);
      if (mounted) {
        Haptics.success();
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        Haptics.warning();
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('Add charge')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledTextField(
                  label: 'Description',
                  controller: _description,
                  hint: 'Electricity — May 2026',
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Description is required'
                      : null,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Amount (₱)',
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  validator: (v) {
                    // Tolerate human formatting ("1,500.50") before the
                    // backend's 2-decimal shape check.
                    final text = normalizeAmountText(v ?? '');
                    final n = double.tryParse(text);
                    if (n == null || n <= 0 || !_amountPattern.hasMatch(text)) {
                      return 'Enter a valid amount';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Due date',
                        style: Theme.of(context).textTheme.labelMedium),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _pickDueDate,
                      borderRadius: BorderRadius.circular(8),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          suffixIcon: Icon(Icons.event_outlined),
                        ),
                        child: Text(
                          formatDate(_dueDate),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .copyWith(color: colors.danger),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Add charge'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
