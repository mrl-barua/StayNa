import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../l10n/l10n.dart';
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
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppTopBar(title: l10n.billsAddChargeAction, close: true),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(
            label: l10n.billsAddChargeAction,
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
                  label: l10n.billsDescriptionLabel,
                  controller: _description,
                  hint: l10n.billsDescriptionHint,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? l10n.billsDescriptionRequired
                      : null,
                ),
                Gaps.h16,
                LabeledTextField(
                  label: l10n.billsAmountLabel,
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
                      return l10n.billsAmountInvalid;
                    }
                    return null;
                  },
                ),
                Gaps.h16,
                Padding(
                  padding: const EdgeInsets.only(
                    left: Insets.xs,
                    bottom: Insets.sm,
                  ),
                  child: Text(l10n.billsFieldDueDate, style: text.titleSmall),
                ),
                // A surface pill like the fields above; opens the picker.
                Material(
                  color: context.colors.surface,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _pickDueDate,
                    child: Container(
                      constraints:
                          const BoxConstraints(minHeight: Sizes.action),
                      padding: const EdgeInsets.symmetric(
                        horizontal: Insets.cardPad,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              formatDate(_dueDate),
                              style: text.bodyLarge,
                            ),
                          ),
                          const Icon(Icons.event_outlined, size: IconSizes.md),
                        ],
                      ),
                    ),
                  ),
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
