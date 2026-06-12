import 'package:boarding_house/core/theme/app_colors.dart';
import 'package:boarding_house/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('themes expose semantic color tokens', () {
    expect(AppTheme.light().extension<AppColors>(), isNotNull);
    expect(AppTheme.dark().extension<AppColors>(), isNotNull);
  });
}
