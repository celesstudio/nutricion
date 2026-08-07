import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tipografía: serif editorial para los titulares (el aire de club clásico)
/// y una grotesca legible para el cuerpo. El serif se usa con moderación,
/// solo en cifras y titulares.
class AppTypography {
  const AppTypography._();

  static TextTheme textTheme(Color onSurface) {
    final display = GoogleFonts.instrumentSerif(color: onSurface);
    final body = GoogleFonts.manrope(color: onSurface);

    return TextTheme(
      displayLarge: display.copyWith(fontSize: 38, height: 1.05),
      displayMedium: display.copyWith(fontSize: 32, height: 1.1),
      headlineMedium: display.copyWith(fontSize: 26),
      headlineSmall: display.copyWith(fontSize: 22),
      titleLarge: body.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
      titleMedium: body.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      bodyLarge: body.copyWith(fontSize: 15),
      bodyMedium: body.copyWith(fontSize: 13.5, height: 1.45),
      bodySmall: body.copyWith(fontSize: 12.5, height: 1.4),
      labelLarge: body.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
      // Rótulos en versalitas del diseño ("PRÁCTICA DE HOY", "DEL CLUB").
      labelSmall: body.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    );
  }
}
