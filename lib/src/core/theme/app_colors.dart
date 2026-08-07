import 'package:flutter/material.dart';

/// Paleta de la marca Celes, compartida con el resto de apps: base carbón y
/// acento oro viejo. Una sola decisión de color con carácter; el resto,
/// neutro y sobrio.
class AppColors {
  const AppColors._();

  // Acento de marca (degradado oro)
  static const Color accent = Color(0xFFD9A94A);
  static const Color accentLight = Color(0xFFEAC666);
  static const Color accentDark = Color(0xFFBF8F2B);

  /// Tinta sobre superficies de acento (texto dentro del oro).
  static const Color onAccent = Color(0xFF1A1305);
  static const Color onAccentSoft = Color(0xFF4D380D);

  // Neutros (carbón)
  static const Color carbon900 = Color(0xFF0B0B0D); // fondo app
  static const Color carbon800 = Color(0xFF141417); // tarjetas
  static const Color carbon700 = Color(0xFF1C1C20); // chips inactivos
  static const Color carbon600 = Color(0xFF26262B); // pistas de progreso
  static const Color carbon300 = Color(0xFF7D7A71); // texto terciario
  static const Color carbon200 = Color(0xFF9E9A8F); // texto secundario
  static const Color carbon100 = Color(0xFFF3EFE6); // texto principal

  // Claros (marfil): mismo carácter cálido que el carbón, en positivo.
  static const Color surfaceLight = Color(0xFFFAF8F3); // fondo app
  static const Color surfaceLightAlt = Color(0xFFF1ECE0); // tarjetas / nav
  static const Color surfaceLightSunken = Color(0xFFE7E1D3); // pistas, chips

  // Tintas sobre claro (espejo de los carbón, con contraste AA sobre marfil).
  static const Color inkLight = Color(0xFF1B1A16); // texto principal
  static const Color inkLightSoft = Color(0xFF57534A); // texto secundario
  static const Color inkLightFaint = Color(0xFF8A857A); // texto terciario

  // Macros: tres colores distintos, porque hay sitios donde los tres se
  // pintan juntos —las barras agrupadas del historial— y con un solo tono no
  // se distinguiría cuál es cuál. Se quedan en el registro cálido de la marca
  // (el oro entre ellos) en lugar de tirar de primarios sueltos, así siguen
  // leyéndose como una familia. Solo en cifras y barras pequeñas, nunca como
  // superficie.
  static const Color protein = Color(0xFFC96F4A); // terracota
  static const Color carbs = accent; // oro de marca
  static const Color fat = Color(0xFF8FA86B); // oliva

  // Marcadores del día. Son los dos únicos sitios donde la app se sale del
  // oro: el agua y el ejercicio se distinguen por color, no por posición.
  // Tonos apagados, para que no compitan con el acento de marca.
  static const Color water = Color(0xFF5B9BD9);
  static const Color exercise = Color(0xFFD96A5B);

  // Semánticos
  static const Color success = Color(0xFF5FB98A);
  static const Color info = Color(0xFF8FB3D9);
  static const Color warning = Color(0xFFD9A94A);
  static const Color danger = Color(0xFFE05050);
}
