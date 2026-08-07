import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Paleta semántica que resuelve por brillo. El diseño nació en carbón; esta
/// extensión traduce cada rol (fondo, tarjeta, texto…) a su color en claro u
/// oscuro, para que las pantallas pinten por rol y no por tono concreto.
///
/// Acceso: `context.palette.card`, `context.palette.textSecondary`, …
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.track,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.hairline,
    required this.hairlineStrong,
    required this.goalLine,
    required this.accentWashTop,
    required this.accentWashBottom,
  });

  /// Fondo de la app (scaffold).
  final Color background;

  /// Superficie elevada: tarjetas, diálogos.
  final Color surface;

  /// Superficie apagada: chips inactivos, campos.
  final Color surfaceMuted;

  /// Pista de fondo de barras de progreso.
  final Color track;

  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  /// Filete de separación tenue (bordes de tarjeta, divisores).
  final Color hairline;

  /// Filete algo más marcado (contornos visibles).
  final Color hairlineStrong;

  /// Línea de referencia sobre un gráfico: la del objetivo de calorías.
  ///
  /// Va más marcada que un filete porque no separa, informa: cruza por detrás
  /// de las barras y tiene que leerse contra ellas. En oscuro es blanco puro;
  /// en claro no puede serlo —desaparecería sobre el marfil de la tarjeta— y
  /// se va al extremo contrario, que es lo que allí destaca igual.
  final Color goalLine;

  /// Lavado de acento para miniaturas y banners destacados: un tinte oro
  /// sutil, oscuro sobre carbón y cálido claro sobre marfil. Se usa en
  /// degradado de [accentWashTop] a [accentWashBottom].
  final Color accentWashTop;
  final Color accentWashBottom;

  static const AppPalette dark = AppPalette(
    background: AppColors.carbon900,
    surface: AppColors.carbon800,
    surfaceMuted: AppColors.carbon700,
    track: AppColors.carbon600,
    textPrimary: AppColors.carbon100,
    textSecondary: AppColors.carbon200,
    textTertiary: AppColors.carbon300,
    hairline: Color(0x0FFFFFFF), // blanco 6%
    hairlineStrong: Color(0x1FFFFFFF), // blanco 12%
    goalLine: Color(0xFFFFFFFF), // blanco
    accentWashTop: Color(0xFF2A2216), // carbón con tinte oro
    accentWashBottom: Color(0xFF17130A),
  );

  static const AppPalette light = AppPalette(
    background: AppColors.surfaceLight,
    surface: AppColors.surfaceLightAlt,
    surfaceMuted: AppColors.surfaceLightSunken,
    track: AppColors.surfaceLightSunken,
    textPrimary: AppColors.inkLight,
    textSecondary: AppColors.inkLightSoft,
    textTertiary: AppColors.inkLightFaint,
    hairline: Color(0x14000000), // negro 8%
    hairlineStrong: Color(0x24000000), // negro 14%
    goalLine: AppColors.inkLight, // el contrario del blanco sobre marfil
    accentWashTop: Color(0xFFF6ECD4), // marfil con tinte oro
    accentWashBottom: Color(0xFFEFE1C4),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? track,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? hairline,
    Color? hairlineStrong,
    Color? goalLine,
    Color? accentWashTop,
    Color? accentWashBottom,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      track: track ?? this.track,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      hairline: hairline ?? this.hairline,
      hairlineStrong: hairlineStrong ?? this.hairlineStrong,
      goalLine: goalLine ?? this.goalLine,
      accentWashTop: accentWashTop ?? this.accentWashTop,
      accentWashBottom: accentWashBottom ?? this.accentWashBottom,
    );
  }

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      track: Color.lerp(track, other.track, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      hairlineStrong: Color.lerp(hairlineStrong, other.hairlineStrong, t)!,
      goalLine: Color.lerp(goalLine, other.goalLine, t)!,
      accentWashTop: Color.lerp(accentWashTop, other.accentWashTop, t)!,
      accentWashBottom: Color.lerp(
        accentWashBottom,
        other.accentWashBottom,
        t,
      )!,
    );
  }
}

extension AppPaletteX on BuildContext {
  /// Paleta semántica del tema activo. Cae a la oscura si no hay extensión.
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;
}
