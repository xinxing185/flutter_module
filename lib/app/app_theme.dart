import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static final light = _buildLightTheme(highContrast: false);
  static final highContrastLight = _buildLightTheme(highContrast: true);

  static ThemeData _buildLightTheme({required bool highContrast}) {
    final colors = ColorScheme.fromSeed(
      seedColor: AppColors.brandPrimary,
      primary: AppColors.brandPrimary,
      onPrimary: AppColors.onBrandPrimary,
      surface: AppColors.pageSurface,
      onSurface: AppColors.primaryText,
      onSurfaceVariant: highContrast
          ? AppColors.primaryText
          : AppColors.secondaryContent,
      surfaceContainerLow: AppColors.controlSurface,
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      borderSide: highContrast
          ? BorderSide(color: colors.onSurface)
          : BorderSide.none,
    );

    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarThemeData(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        titleTextStyle: TextStyle(
          color: colors.onSurface,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      textTheme: TextTheme(
        titleSmall: TextStyle(
          color: colors.onSurface,
          fontWeight: FontWeight.w600,
        ),
        bodySmall: TextStyle(
          color: highContrast ? colors.onSurface : AppColors.captionText,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        hintStyle: TextStyle(
          color: highContrast ? colors.onSurface : AppColors.inputHintText,
        ),
        filled: true,
        fillColor: colors.surfaceContainerLow,
        contentPadding: const EdgeInsets.all(14),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: colors.primary),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          disabledBackgroundColor: AppColors.disabledPrimaryButtonBackground,
          disabledForegroundColor: colors.onPrimary,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          ...const PageTransitionsTheme().builders,
          TargetPlatform.android: const _AndroidPageTransitionsBuilder(),
        },
      ),
    );
  }
}

/// 容器内页面向右退出，下面一页保持原位，与 Android 宿主风格一致。
class _AndroidPageTransitionsBuilder extends PageTransitionsBuilder {
  const _AndroidPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return SlideTransition(
      position: animation.drive(
        Tween(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOutQuad)),
      ),
      child: child,
    );
  }
}
