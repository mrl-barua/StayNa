import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/image_picking.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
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
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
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
    setState(() {
      _error = null;
      _proofError = _proof == null ? 'A proof photo is required' : null;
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
          const SnackBar(content: Text('Payment submitted for review')),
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
    final remaining = widget.bill?.remaining;
    return Scaffold(
      appBar: AppBar(title: const Text('Submit payment')),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + navBarInset(context)),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledTextField(
                  label: 'Amount paid (₱)',
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  helper: remaining == null
                      ? 'Partial payments are allowed'
                      : 'Remaining balance: ${formatPeso(remaining)} — '
                          'partial payments are allowed',
                  validator: (v) {
                    final n = parseAmount(v);
                    if (n == null || n <= 0) return 'Enter a valid amount';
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
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.error_outline,
                                size: 16, color: colors.warning),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'More than the remaining '
                                '${formatPeso(remaining)} — the extra will '
                                'still need owner approval',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall!
                                    .copyWith(color: colors.warning),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 24),
                Text('Proof of payment',
                    style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(height: 8),
                _ProofPicker(proof: _proof, onTap: _pickProof),
                if (_proofError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _proofError!,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall!
                        .copyWith(color: colors.danger),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  ErrorBanner(message: _error!),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Submit for review'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProofPicker extends StatelessWidget {
  const _ProofPicker({required this.proof, required this.onTap});

  final XFile? proof;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Container(
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.divider),
          ),
          clipBehavior: Clip.antiAlias,
          child: proof == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo_outlined,
                        size: 48, color: colors.textSecondary),
                    const SizedBox(height: 8),
                    Text(
                      'Add a photo of your receipt or deposit slip',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium!
                          .copyWith(color: colors.textSecondary),
                    ),
                  ],
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(File(proof!.path), fit: BoxFit.cover),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Change photo',
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall!
                              .copyWith(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
