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
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../l10n/l10n.dart';
import '../application/tickets_providers.dart';
import '../data/tickets_repository.dart';
import '../domain/models.dart';
import 'widgets/ticket_widgets.dart';

const _maxPhotos = 3;

/// Side of a photo tile: two tap floors plus a gap.
const double _photoTile = Sizes.tap * 2 + Insets.sm;

/// Full-screen creation flow: category, title, description, optional photos.
class NewTicketScreen extends ConsumerStatefulWidget {
  const NewTicketScreen({super.key});

  @override
  ConsumerState<NewTicketScreen> createState() => _NewTicketScreenState();
}

class _NewTicketScreenState extends ConsumerState<NewTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  TicketCategory _category = TicketCategory.maintenance;
  final List<XFile> _photos = [];
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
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
    // Compressed client-side (DESIGN.md), same settings as payment proofs.
    final picked = await pickImageSafely(
      context,
      source: source,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (picked != null && mounted) {
      setState(() => _photos.add(picked));
    }
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await ref.read(ticketsRepositoryProvider).create(
            category: _category,
            title: _title.text.trim(),
            description: _description.text.trim(),
            photos: _photos,
          );
      ref.invalidate(myTicketsProvider);
      if (mounted) {
        Haptics.success();
        final l10n = context.l10n;
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.ticketsFiledSnackbar)),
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
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppTopBar(title: l10n.ticketsNewTicketTitle, close: true),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(
            label: l10n.ticketsFileButton,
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
                _FieldLabel(l10n.ticketsCategoryLabel),
                FilterPills<TicketCategory>(
                  options: {
                    for (final category in TicketCategory.values)
                      category: ticketCategoryLabel(context, category),
                  },
                  selected: _category,
                  onChanged: (category) =>
                      setState(() => _category = category),
                ),
                Gaps.h16,
                LabeledTextField(
                  label: l10n.ticketsTitleFieldLabel,
                  controller: _title,
                  hint: l10n.ticketsTitleFieldHint,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? l10n.ticketsTitleRequired
                      : null,
                ),
                Gaps.h16,
                LabeledTextField(
                  label: l10n.ticketsDescriptionFieldLabel,
                  controller: _description,
                  hint: l10n.ticketsDescriptionFieldHint,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 5,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? l10n.ticketsDescriptionRequired
                      : null,
                ),
                Gaps.h16,
                _FieldLabel(l10n.ticketsPhotosLabel(_maxPhotos)),
                _PhotoStrip(
                  photos: _photos,
                  onAdd: _photos.length < _maxPhotos ? _addPhoto : null,
                  onRemove: (index) => setState(() => _photos.removeAt(index)),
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

class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({
    required this.photos,
    required this.onAdd,
    required this.onRemove,
  });

  final List<XFile> photos;
  final VoidCallback? onAdd;
  final void Function(int index) onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Wrap(
      spacing: Insets.sm,
      runSpacing: Insets.sm,
      children: [
        for (var i = 0; i < photos.length; i++)
          SizedBox.square(
            dimension: _photoTile,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: AppRadius.controlAll,
                  child: Image.file(File(photos[i].path), fit: BoxFit.cover),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton(
                    tooltip: l10n.ticketsRemovePhotoTooltip,
                    onPressed: () => onRemove(i),
                    icon: const Icon(Icons.close, size: IconSizes.sm),
                    // A small ink circle inside a 44 tap target.
                    style: IconButton.styleFrom(
                      backgroundColor: colors.ink,
                      foregroundColor: colors.onInk,
                      minimumSize: const Size.square(Insets.xxl),
                      fixedSize: const Size.square(Insets.xxl),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (onAdd != null)
          Tooltip(
            message: l10n.ticketsAddPhotoTooltip,
            child: Semantics(
              button: true,
              label: l10n.ticketsAddPhotoTooltip,
              child: AppCard(
                nested: true,
                color: colors.sunk,
                padding: EdgeInsets.zero,
                onTap: onAdd,
                child: const SizedBox.square(
                  dimension: _photoTile,
                  child: Icon(Icons.add_a_photo_outlined, size: IconSizes.lg),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
