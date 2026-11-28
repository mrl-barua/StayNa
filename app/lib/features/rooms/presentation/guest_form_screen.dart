import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/image_picking.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../l10n/l10n.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';

/// Photo circle: the large avatar plus one spacing step.
const double _photoSize = Sizes.avatarLg + Insets.xl;

/// Add a guest to a tenancy (name + optional photo + optional fee), or edit
/// an existing guest (name + fee; photo can't be changed after add).
class GuestFormScreen extends ConsumerStatefulWidget {
  const GuestFormScreen({
    super.key,
    required this.tenancyId,
    required this.roomId,
    this.existing,
  });

  final String tenancyId;
  final String roomId;
  final Guest? existing;

  @override
  ConsumerState<GuestFormScreen> createState() => _GuestFormScreenState();
}

class _GuestFormScreenState extends ConsumerState<GuestFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _fee = TextEditingController(text: _money(widget.existing?.feeAmount));
  XFile? _photo;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.existing != null;

  static String? _money(double? value) {
    if (value == null) return null;
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : '$value';
  }

  @override
  void dispose() {
    _name.dispose();
    _fee.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final l10n = context.l10n;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Insets.lg,
            0,
            Insets.lg,
            Insets.md,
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
    final picked = await pickImageSafely(
      context,
      source: source,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (picked != null && mounted) {
      setState(() => _photo = picked);
    }
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final feeText = _fee.text.trim();
    final fee = feeText.isEmpty ? null : double.tryParse(feeText);
    try {
      final repository = ref.read(roomsRepositoryProvider);
      if (_isEdit) {
        await repository.updateGuest(
          widget.existing!.id,
          name: _name.text.trim(),
          feeAmount: fee,
        );
      } else {
        await repository.addGuest(
          widget.tenancyId,
          name: _name.text.trim(),
          feeAmount: fee,
          photo: _photo,
        );
      }
      ref.invalidate(tenancyGuestsProvider(widget.tenancyId));
      ref.invalidate(roomDetailProvider(widget.roomId));
      if (mounted) {
        Haptics.success();
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        Haptics.warning();
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e, context.l10n);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppTopBar(
        title: _isEdit ? l10n.guestFormEditTitle : l10n.guestFormAddTitle,
        close: true,
      ),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(
            label: _isEdit ? l10n.profileSaveChanges : l10n.guestFormAddTitle,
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
                if (!_isEdit) ...[
                  Center(
                    child: _GuestPhotoPicker(
                      photo: _photo,
                      onTap: _pickPhoto,
                    ),
                  ),
                  Gaps.h24,
                ] else if (widget.existing!.photoPath != null) ...[
                  Center(
                    child: ClipOval(
                      child: SizedBox.square(
                        dimension: _photoSize,
                        child: AuthImage(
                          path: widget.existing!.photoPath!,
                          cacheWidth: _photoSize.toInt(),
                        ),
                      ),
                    ),
                  ),
                  Gaps.h24,
                ],
                LabeledTextField(
                  label: l10n.guestNameLabel,
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? l10n.validatorNameRequired
                      : null,
                ),
                Gaps.h16,
                LabeledTextField(
                  label: l10n.guestFeeLabel,
                  controller: _fee,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  helper: _isEdit
                      ? l10n.guestFeeHelperEdit
                      : l10n.guestFeeHelperAdd,
                  onFieldSubmitted: (_) => _save(),
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    if (text.isEmpty) return null;
                    final n = double.tryParse(text);
                    if (n == null || n < 0) {
                      return l10n.roomsInvalidAmountValidator;
                    }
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

class _GuestPhotoPicker extends StatelessWidget {
  const _GuestPhotoPicker({required this.photo, required this.onTap});

  final XFile? photo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: context.l10n.profileTakePhoto,
      child: Material(
        color: colors.sunk,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: _photoSize,
            child: photo != null
                ? Image.file(File(photo!.path), fit: BoxFit.cover)
                : Icon(
                    Icons.add_a_photo_outlined,
                    size: IconSizes.lg,
                    color: colors.textPrimary,
                  ),
          ),
        ),
      ),
    );
  }
}
