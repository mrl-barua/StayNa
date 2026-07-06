import 'package:boarding_house/core/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_theme.dart';

void main() {
  test('themes expose semantic color tokens', () {
    expect(testLightTheme().extension<AppColors>(), isNotNull);
    expect(testDarkTheme().extension<AppColors>(), isNotNull);
  });
}
