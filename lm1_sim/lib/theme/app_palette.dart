// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// The app palette, following the active theme.
///
/// Widgets read it through `context.colors` (never hard-code a color), so
/// the same screen renders correctly in Light and Dark. Painters receive
/// the palette from their widget.
///
/// Roles:
/// - [accent]: accent for text, icons and outlines. Always readable on
///   [surface].
/// - [accentFill] / [onAccent]: a solid accent fill (buttons, selected
///   chips) and the text to put on it. In light mode the fill stays lime
///   while [accent] darkens, because lime text is unreadable on white.
/// - [accentDim]: a quiet accent tint for badges and selection highlights.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bg,
    required this.surface,
    required this.surfaceHigh,
    required this.stroke,
    required this.accent,
    required this.accentFill,
    required this.onAccent,
    required this.accentDim,
    required this.textPrimary,
    required this.textSecondary,
    required this.good,
    required this.warn,
    required this.bad,
    required this.tracer,
  });

  static const dark = AppPalette(
    bg: Color(0xFF0E120D), // near-black with green-gray cast
    surface: Color(0xFF161B14),
    surfaceHigh: Color(0xFF1E251B),
    stroke: Color(0xFF2A3324),
    accent: Color(0xFFA8C64E), // military olive-lime
    accentFill: Color(0xFFA8C64E),
    onAccent: Color(0xFF0E120D),
    accentDim: Color(0xFF4A5A22), // darker olive
    textPrimary: Color(0xFFF3F5EC), // near-white, warm tint
    textSecondary: Color(0xFF97A08A),
    good: Color(0xFF4ADE80),
    warn: Color(0xFFFACC15),
    bad: Color(0xFFF87171),
    tracer: Color(0xFFFF8A3D), // orange tracer on side view
  );

  static const light = AppPalette(
    bg: Color(0xFFF7F8F4),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFEEF1E8),
    stroke: Color(0xFFDFE3D6),
    accent: Color(0xFF4A5A22), // olive: lime is too pale for white
    accentFill: Color(0xFFA8C64E),
    onAccent: Color(0xFF141A0E),
    accentDim: Color(0xFFC2D18F),
    textPrimary: Color(0xFF232819),
    textSecondary: Color(0xFF6B7360),
    good: Color(0xFF15803D),
    warn: Color(0xFFA16207),
    bad: Color(0xFFB3261E),
    tracer: Color(0xFFE05A10),
  );

  final Color bg;
  final Color surface;
  final Color surfaceHigh;
  final Color stroke;
  final Color accent;
  final Color accentFill;
  final Color onAccent;
  final Color accentDim;
  final Color textPrimary;
  final Color textSecondary;
  final Color good;
  final Color warn;
  final Color bad;
  final Color tracer;

  /// Palette of the theme [context] is rendered in.
  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? dark;

  bool get isDark => this == dark;

  @override
  AppPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceHigh,
    Color? stroke,
    Color? accent,
    Color? accentFill,
    Color? onAccent,
    Color? accentDim,
    Color? textPrimary,
    Color? textSecondary,
    Color? good,
    Color? warn,
    Color? bad,
    Color? tracer,
  }) {
    return AppPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      stroke: stroke ?? this.stroke,
      accent: accent ?? this.accent,
      accentFill: accentFill ?? this.accentFill,
      onAccent: onAccent ?? this.onAccent,
      accentDim: accentDim ?? this.accentDim,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      good: good ?? this.good,
      warn: warn ?? this.warn,
      bad: bad ?? this.bad,
      tracer: tracer ?? this.tracer,
    );
  }

  /// Cross-fades the palettes when the theme switches.
  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      bg: c(bg, other.bg),
      surface: c(surface, other.surface),
      surfaceHigh: c(surfaceHigh, other.surfaceHigh),
      stroke: c(stroke, other.stroke),
      accent: c(accent, other.accent),
      accentFill: c(accentFill, other.accentFill),
      onAccent: c(onAccent, other.onAccent),
      accentDim: c(accentDim, other.accentDim),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      good: c(good, other.good),
      warn: c(warn, other.warn),
      bad: c(bad, other.bad),
      tracer: c(tracer, other.tracer),
    );
  }
}

/// `context.colors` is the short way to read the palette in a build method.
extension AppPaletteContext on BuildContext {
  AppPalette get colors => AppPalette.of(this);
}
