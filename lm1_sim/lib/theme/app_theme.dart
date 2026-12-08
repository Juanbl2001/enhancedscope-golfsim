// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Dark, Trackman-inspired theme tokens. Import [AppColors]/[AppTheme]
/// everywhere instead of hard-coding colors.
class AppColors {
  static const bg = Color(0xFF0E120D); // near-black with green-gray cast
  static const surface = Color(0xFF161B14);
  static const surfaceHigh = Color(0xFF1E251B);
  static const stroke = Color(0xFF2A3324);

  static const accent = Color(0xFFA8C64E); // military olive-lime
  static const accentDim = Color(0xFF4A5A22); // darker olive
  static const textPrimary = Color(0xFFF3F5EC); // near-white, warm tint
  static const textSecondary = Color(0xFF97A08A);
  static const good = Color(0xFF4ADE80);
  static const warn = Color(0xFFFACC15);
  static const bad = Color(0xFFF87171);
  static const tracer = Color(0xFFFF8A3D); // orange tracer on side view
}

/// Shared text styles for page titles and section labels.
class AppType {
  static const pageTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: AppColors.textPrimary,
    height: 1.15,
  );
  static const section = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.1,
    color: AppColors.textSecondary,
  );
}

class AppTheme {
  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.accent,
        secondary: AppColors.accent,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        error: AppColors.bad,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bg,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.accentDim,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? AppColors.accent
                  : AppColors.textSecondary,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              color: states.contains(WidgetState.selected)
                  ? AppColors.accent
                  : AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            )),
      ),
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          side: BorderSide(color: AppColors.stroke),
        ),
      ),
      dividerColor: AppColors.stroke,
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
    );
  }
}

/// Formats doubles like `142.3` -> "142", 89.9 -> "90" for metric tiles.
String metric0(double v) => v.round().toString();
