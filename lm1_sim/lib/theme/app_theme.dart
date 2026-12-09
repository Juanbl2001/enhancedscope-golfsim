// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'app_palette.dart';

export 'app_palette.dart';

/// Dark (default) and light themes, both built on [AppPalette].
class AppTheme {
  static ThemeData dark() => _build(AppPalette.dark);

  /// Clean light variant: Apple-style off-white surfaces with the same
  /// olive accent. Used when the user picks Light (or System resolves light).
  static ThemeData light() => _build(AppPalette.light);

  static ThemeData _build(AppPalette p) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: p.isDark ? Brightness.dark : Brightness.light,
    );
    final chipIcon = WidgetStateProperty.resolveWith((states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? p.accent
              : p.textSecondary,
        ));
    final chipLabel = WidgetStateProperty.resolveWith((states) => TextStyle(
          color: states.contains(WidgetState.selected)
              ? p.accent
              : p.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ));

    return base.copyWith(
      scaffoldBackgroundColor: p.bg,
      colorScheme: base.colorScheme.copyWith(
        primary: p.accent,
        secondary: p.accent,
        surface: p.surface,
        onSurface: p.textPrimary,
        error: p.bad,
      ),
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.bg,
        foregroundColor: p.textPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: p.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: p.surface,
        indicatorColor:
            p.isDark ? p.accentDim : p.accentFill.withValues(alpha: 0.35),
        iconTheme: chipIcon,
        labelTextStyle: chipLabel,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          side: BorderSide(color: p.stroke),
        ),
      ),
      dividerColor: p.stroke,
      textTheme: base.textTheme.apply(
        bodyColor: p.textPrimary,
        displayColor: p.textPrimary,
      ),
    );
  }
}

/// Shared text styles for page titles and section labels. They take the
/// palette because the colors follow the theme.
class AppType {
  static TextStyle pageTitle(AppPalette p) => TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: p.textPrimary,
        height: 1.15,
      );

  static TextStyle section(AppPalette p) => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        color: p.textSecondary,
      );
}

/// Formats doubles like `142.3` -> "142", 89.9 -> "90" for metric tiles.
String metric0(double v) => v.round().toString();
