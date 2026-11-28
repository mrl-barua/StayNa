import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/image_picking.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../l10n/l10n.dart';
import '../application/bills_providers.dart';
import '../data/bills_repository.dart';
import '../domain/models.dart';

/// Full-screen creation flow: amount + proof photo, then submit for review.
class SubmitPaymentScreen extends ConsumerStatefulWidget {
  const SubmitPaymentScreen({super.key, required this.billId, this.bill});

  final String billId;
  final Bill? bill;

  @override
  ConsumerState<SubmitPaymentScreen> createState() =>
      _SubmitPaymentScreenState();
}

class _SubmitPaymentScreenState extends ConsumerState<SubmitPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
      text: widget.bill == null ? null : _trimZeros(widget.bill!.remaining));
  XFile? _proof;
  bool _submitting = false;
  String? _error;
  String? _proofError;

  static String _trimZeros(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickProof() async {
    final l10n = context.l10n;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Insets.lg,
            0,
            Insets.lg,
            Insets.lg,
          ),
          child: AppCard(
            padding: const EdgeInsets.symmetric(vertical: Insets.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListRow(
                  title: l10n.profileTakePhoto,
                  onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
                ),
                ListRow(
                  title: l10n.profileChooseFromGallery,
                  onTap: () =>
                      Navigator.pop(sheetContext, ImageSource.gallery),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    // Compressed client-side (DESIGN.md) — receipts stay readable at 1600px.
    final picked = await pickImageSafely(
      context,
      source: source,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (picked != null && mounted) {
      setState(() {
        _proof = picked;
        _proofError = null;
      });
    }
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    setState(() {
      _error = null;
      _proofError = _proof == null ? l10n.paymentsProofRequired : null;
    });
    if (!_formKey.currentState!.validate() || _proof == null) return;
    setState(() => _submitting = true);
    try {
      await ref.read(billsRepositoryProvider).submitPayment(
            widget.billId,
            amount: parseAmount(_amount.text)!,
            proof: _proof!,
          );
      ref.invalidate(myBillsProvider);
      ref.invalidate(billDetailProvider(widget.billId));
      if (mounted) {
        Haptics.success();
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.paymentsSubmittedSnackbar)),
        );
      }
    } catch (e) {
      if (mounted) {
        Haptics.warning();
        setState(() {
          _submitting = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final remaining = widget.bill?.remaining;
    return Scaffold(
      appBar: AppTopBar(title: l10n.billsSubmitPaymentAction, close: true),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(
            label: l10n.paymentsSubmitForReviewButton,
            large: true,
            busy: _submitting,
            onPressed: _submit,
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
                  label: l10n.paymentsAmountPaidLabel,
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  helper: remaining == null
                      ? l10n.paymentsPartialAllowedHelper
                      : l10n.paymentsRemainingBalanceHelper(
                          formatPeso(remaining)),
                  validator: (v) {
                    final n = parseAmount(v);
                    if (n == null || n <= 0) return l10n.billsAmountInvalid;
                    return null;
                  },
                ),
                // Non-blocking overpay warning: partial-payment model lets the
                // owner judge the extra, but the tenant should know upfront.
                if (remaining != null)
                  ListenableBuilder(
                    listenable: _amount,
                    builder: (context, _) {
                      final entered = parseAmount(_amount.text);
                      if (entered == null || entered <= remaining) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(
                          top: Insets.sm,
                          left: Insets.xs,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: IconSizes.sm,
                              color: colors.warning,
                            ),
                            Gaps.w8,
                            Expanded(
                              child: Text(
                                l10n.paymentsOverpayWarning(
                                    formatPeso(remaining)),
                                style: text.bodySmall!
                                    .copyWith(color: colors.warning),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                Gaps.h24,
                _ProofPicker(proof: _proof, onTap: _pickProof),
                if (_proofError != null) ...[
                  Gaps.h8,
                  Padding(
                    padding: const EdgeInsets.only(left: Insets.xs),
                    child: Text(
                      _proofError!,
                      style: text.bodySmall!.copyWith(color: colors.danger),
                    ),
                  ),
                ],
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

/// The proof photo: a sunk block asking for it, then the photo itself with a
/// circle button to change it.
class _ProofPicker extends StatelessWidget {
  const _ProofPicker({required this.proof, required this.onTap});

  final XFile? proof;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    if (proof == null) {
      return AppCard(
        color: context.colors.sunk,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: Insets.cardPad,
          vertical: Insets.xxl,
        ),
        child: Column(
          children: [
            const Icon(Icons.photo_camera_outlined, size: IconSizes.lg),
            Gaps.h12,
            Text(l10n.paymentsProofOfPaymentLabel, style: text.titleMedium),
            Gaps.h8,
            Text(
              l10n.paymentsAddProofPhotoHint,
              textAlign: TextAlign.center,
              style: text.bodyMedium,
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: Insets.xs, bottom: Insets.sm),
          child: Text(l10n.paymentsProofOfPaymentLabel, style: text.titleSmall),
        ),
        ClipRRect(
          borderRadius: AppRadius.cardAll,
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(File(proof!.path), fit: BoxFit.cover),
                Positioned(
                  right: Insets.md,
                  bottom: Insets.md,
                  child: CircleButton(
                    icon: Icons.edit_outlined,
                    tooltip: l10n.paymentsChangePhotoLabel,
                    onPressed: onTap,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
