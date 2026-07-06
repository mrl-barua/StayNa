import 'package:boarding_house/core/theme/app_colors.dart';
import 'package:boarding_house/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Default-palette themes for widget tests. Production always goes through
/// [AppTheme.build] with the user-selected palette; these fixed variants only
/// exist so tests don't repeat the palette plumbing.
ThemeData testLightTheme() => AppTheme.build(AppColors.light, Brightness.light);

ThemeData testDarkTheme() => AppTheme.build(AppColors.dark, Brightness.dark);
