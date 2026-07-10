import 'package:boarding_house/core/utils/image_picking.dart';
import 'package:boarding_house/l10n/gen/app_localizations_en.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  final l10n = AppLocalizationsEn();

  group('imagePickerErrorMessage', () {
    test('permission denials point at Settings, per source', () {
      expect(
        imagePickerErrorMessage(
          l10n,
          PlatformException(code: 'camera_access_denied'),
          ImageSource.camera,
        ),
        contains('camera access in Settings'),
      );
      expect(
        imagePickerErrorMessage(
          l10n,
          PlatformException(code: 'photo_access_denied'),
          ImageSource.gallery,
        ),
        contains('photo access in Settings'),
      );
    });

    test('other platform failures get a generic retry hint', () {
      expect(
        imagePickerErrorMessage(
          l10n,
          PlatformException(code: 'no_available_camera'),
          ImageSource.camera,
        ),
        'Could not open the camera. Please try again.',
      );
      expect(
        imagePickerErrorMessage(
          l10n,
          PlatformException(code: 'already_active'),
          ImageSource.gallery,
        ),
        'Could not open your photos. Please try again.',
      );
    });
  });
}
