import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/image_picking.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../l10n/l10n.dart';
import '../application/tickets_providers.dart';
import '../data/tickets_repository.dart';
import '../domain/models.dart';
import 'widgets/ticket_widgets.dart';

const _maxPhotos = 3;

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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.profileTakePhoto),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.profileChooseFromGallery),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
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
      appBar: AppBar(title: Text(l10n.ticketsNewTicketTitle)),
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
                Text(l10n.ticketsCategoryLabel,
                    style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final category in TicketCategory.values)
                      ChoiceChip(
                        label: Text(ticketCategoryLabel(context, category)),
                        selected: _category == category,
                        onSelected: (_) =>
                            setState(() => _category = category),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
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
                const SizedBox(height: 24),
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
                const SizedBox(height: 24),
                Text(l10n.ticketsPhotosLabel(_maxPhotos),
                    style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(height: 8),
                _PhotoStrip(
                  photos: _photos,
                  onAdd: _photos.length < _maxPhotos ? _addPhoto : null,
                  onRemove: (index) => setState(() => _photos.removeAt(index)),
                ),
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
                      : Text(l10n.ticketsFileButton),
                ),
              ],
            ),
          ),
        ),
      ),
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
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (var i = 0; i < photos.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(photos[i].path),
                      width: 96,
                      height: 96,
                      fit: BoxFit.cover,
                    ),
                  ),
                  // Padded hit area so the remove target is ~36dp, not the
                  // bare 20dp glyph (no-precision-required).
                  Positioned(
                    top: 0,
                    right: 0,
                    child: InkWell(
                      onTap: () => onRemove(i),
                      customBorder: const CircleBorder(),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close,
                              size: 16, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (onAdd != null)
            InkWell(
              onTap: onAdd,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.divider),
                ),
                child: Icon(Icons.add_a_photo_outlined,
                    color: colors.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}
