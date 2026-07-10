import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../l10n/l10n.dart';

/// Wraps [ImagePicker.pickImage] so a platform failure (denied camera/photo
/// permission, no camera app, ...) surfaces as a helpful snackbar instead of
/// an unhandled crash. Returns null when nothing was picked or picking failed.
Future<XFile?> pickImageSafely(
  BuildContext context, {
  required ImageSource source,
  double? maxWidth,
  int? imageQuality,
}) async {
  try {
    return await ImagePicker().pickImage(
      source: source,
      maxWidth: maxWidth,
      imageQuality: imageQuality,
    );
  } on PlatformException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(imagePickerErrorMessage(context.l10n, e, source))),
      );
    }
    return null;
  }
}

/// User-facing message for a picker [PlatformException]. Permission denials
/// (image_picker codes like `camera_access_denied` / `photo_access_denied`)
/// point at Settings; anything else gets a generic retry hint.
@visibleForTesting
String imagePickerErrorMessage(
    AppLocalizations l10n, PlatformException e, ImageSource source) {
  final code = e.code.toLowerCase();
  final denied = code.contains('denied') || code.contains('permission');
  if (denied) {
    return source == ImageSource.camera
        ? l10n.imagePickCameraDenied
        : l10n.imagePickPhotosDenied;
  }
  return source == ImageSource.camera
      ? l10n.imagePickCameraFailed
      : l10n.imagePickPhotosFailed;
}
