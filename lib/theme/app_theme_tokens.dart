import 'package:flutter/material.dart';

Color adaptiveOnColor(Color color) {
  return Colors.white;
}

@immutable
class AppThemeTokens extends ThemeExtension<AppThemeTokens> {
  final Color gradientStart;
  final Color gradientEnd;
  final Color accent;
  final Color onAccent;

  const AppThemeTokens({
    required this.gradientStart,
    required this.gradientEnd,
    required this.accent,
    required this.onAccent,
  });

  static AppThemeTokens fallback(ColorScheme scheme) {
    final accent = scheme.primary;
    return AppThemeTokens(
      gradientStart: const Color(0xFF0D1F17),
      gradientEnd: const Color(0xFF1C3F2A),
      accent: accent,
      onAccent: adaptiveOnColor(accent),
    );
  }

  @override
  AppThemeTokens copyWith({
    Color? gradientStart,
    Color? gradientEnd,
    Color? accent,
    Color? onAccent,
  }) {
    return AppThemeTokens(
      gradientStart: gradientStart ?? this.gradientStart,
      gradientEnd: gradientEnd ?? this.gradientEnd,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
    );
  }

  @override
  AppThemeTokens lerp(ThemeExtension<AppThemeTokens>? other, double t) {
    if (other is! AppThemeTokens) return this;
    final lerpedAccent = Color.lerp(accent, other.accent, t) ?? accent;
    return AppThemeTokens(
      gradientStart:
          Color.lerp(gradientStart, other.gradientStart, t) ?? gradientStart,
      gradientEnd: Color.lerp(gradientEnd, other.gradientEnd, t) ?? gradientEnd,
      accent: lerpedAccent,
      onAccent: adaptiveOnColor(lerpedAccent),
    );
  }
}
