import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/image_picking.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../data/profiles_repository.dart';

/// Full-screen self-service profile edit (owner or tenant): avatar, name,
/// phone. Email and role are not editable here. [user] is the fast path
/// (pushed from the profile screen); when null — a cold deep-link tap — the
/// signed-in user is resolved from the auth controller (which restores
/// /auth/me on cold start) so the screen still opens.
class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key, this.user});

  final AuthUser? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final passed = user;
    if (passed != null) return _EditProfileBody(user: passed);

    final l10n = context.l10n;
    final auth = ref.watch(authControllerProvider);
    return auth.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.profileEditTitle)),
        body: const SkeletonList(rows: 3),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.profileEditTitle)),
        body: ErrorRetryView(
          error: error,
          onRetry: () =>
              ref.read(authControllerProvider.notifier).retryRestore(),
        ),
      ),
      // A signed-out user never reaches this route (auth redirect), but fail
      // soft rather than crash if it ever happens.
      data: (resolved) => resolved == null
          ? Scaffold(
              appBar: AppBar(title: Text(l10n.profileEditTitle)),
              body: EmptyStateView(
                icon: Icons.person_off_outlined,
                title: l10n.profileNotSignedIn,
                message: l10n.profileLogInToEdit,
              ),
            )
          : _EditProfileBody(user: resolved),
    );
  }
}

class _EditProfileBody extends ConsumerStatefulWidget {
  const _EditProfileBody({required this.user});

  final AuthUser user;

  @override
  ConsumerState<_EditProfileBody> createState() => _EditProfileBodyState();
}

class _EditProfileBodyState extends ConsumerState<_EditProfileBody> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.name);
  late final _phone = TextEditingController(text: widget.user.phone);
  XFile? _photo;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(sheetContext.l10n.profileTakePhoto),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(sheetContext.l10n.profileChooseFromGallery),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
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
    try {
      await ref.read(profilesRepositoryProvider).updateMe(
            name: _name.text.trim(),
            phone: _phone.text.trim(),
            photo: _photo,
          );
      // Refresh /auth/me so the avatar/name/phone update everywhere.
      await ref.read(authControllerProvider.notifier).refreshUser();
      if (mounted) {
        Haptics.success();
        final message = context.l10n.profileUpdated;
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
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
      appBar: AppBar(title: Text(l10n.profileEditTitle)),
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
                Center(
                  child: _AvatarPicker(
                    photo: _photo,
                    avatarPath: widget.user.avatarPath,
                    fallbackInitial: widget.user.name.isNotEmpty
                        ? widget.user.name[0].toUpperCase()
                        : '?',
                    onTap: _pickPhoto,
                  ),
                ),
                const SizedBox(height: 24),
                LabeledTextField(
                  label: l10n.fieldNameLabel,
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? l10n.validatorNameRequired
                      : null,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: l10n.fieldPhoneOptionalLabel,
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  ErrorBanner(message: _error!),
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
                      : Text(l10n.profileSaveChanges),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AvatarPicker extends StatelessWidget {
  const _AvatarPicker({
    required this.photo,
    required this.avatarPath,
    required this.fallbackInitial,
    required this.onTap,
  });

  final XFile? photo;
  final String? avatarPath;
  final String fallbackInitial;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const size = 96.0;
    Widget inner;
    if (photo != null) {
      inner = Image.file(File(photo!.path), fit: BoxFit.cover);
    } else if (avatarPath != null) {
      inner = AuthImage(path: avatarPath!, cacheWidth: 96);
    } else {
      inner = ColoredBox(
        color: colors.accent,
        child: Center(
          child: Text(
            fallbackInitial,
            style: Theme.of(context)
                .textTheme
                .headlineSmall!
                .copyWith(color: Colors.white),
          ),
        ),
      );
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(size),
      child: Stack(
        children: [
          ClipOval(
            child: SizedBox(width: size, height: size, child: inner),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: colors.accent,
                shape: BoxShape.circle,
                border: Border.all(color: colors.surface, width: 2),
              ),
              child: const Icon(Icons.edit, size: 14, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
