/// Marcadores del día que se llevan aparte de las comidas: el agua bebida y
/// el ejercicio hecho. Los dos se dibujan igual, como una fila de [steps]
/// iconos que se va llenando, aunque por dentro midan cosas distintas.
class DailyTracker {
  const DailyTracker({this.waterMl = 0, this.exercise = 0});

  /// Iconos de cada marcador. Cinco es lo que cabe holgado al lado del anillo
  /// y da una escala redonda: 2,5 l de agua y una valoración del 1 al 5.
  static const int steps = 5;

  /// Litros que representa cada botella llena de la fila.
  static const double litresPerStep = 0.5;

  /// Tope del marcador de agua. Más allá la fila ya está llena; se sigue
  /// sumando en la cifra, pero los iconos no dan más de sí.
  static const int fullWaterMl = 2500;

  /// Reconstruye el marcador desde una fila de `daily_trackers`.
  factory DailyTracker.fromRow(Map<String, Object?> row) {
    return DailyTracker(
      waterMl: row['water'] as int? ?? 0,
      exercise: row['exercise'] as int? ?? 0,
    );
  }

  /// Agua bebida en mililitros. Se guarda en la unidad más fina que se puede
  /// añadir (el vaso, 250 ml) y no en botellas: así un vaso suelto no obliga
  /// a redondear ni se pierde al sumarlo con medios litros.
  final int waterMl;

  /// Valoración personal del ejercicio del día, del 1 al 5. Cero es «sin
  /// valorar», que no es lo mismo que un día malo.
  final int exercise;

  /// Litros bebidos, para mostrarlos junto a las botellas.
  double get litres => waterMl / 1000;

  /// Botellas llenas de la fila de iconos. Redondea hacia abajo: media
  /// botella no pinta un icono lleno.
  int get waterSteps => (waterMl ~/ (litresPerStep * 1000)).clamp(0, steps);

  DailyTracker copyWith({int? waterMl, int? exercise}) {
    return DailyTracker(
      waterMl: waterMl ?? this.waterMl,
      exercise: exercise ?? this.exercise,
    );
  }

  Map<String, Object?> toRow(String dayKey) {
    return {'day': dayKey, 'water': waterMl, 'exercise': exercise};
  }

  /// Recorta una valoración de ejercicio al rango válido.
  static int clampStep(int value) => value.clamp(0, steps);
}

/// Litros en castellano: coma decimal y sin ceros de relleno ("1,25", "2",
/// "0,5"). Lo comparten la cabecera y el diálogo para que la misma cantidad
/// no se lea de dos formas distintas.
String formatLitres(double litres) {
  final text = litres
      .toStringAsFixed(2)
      // Primero los ceros finales, luego el punto que pueda quedar suelto:
      // 2,00 -> "2" y 1,50 -> "1,5", sin dejar "2," por el camino.
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
  return text.replaceAll('.', ',');
}

/// Cantidad de agua que se puede añadir de un toque. Son las medidas con las
/// que la gente cuenta lo que bebe, no una cifra a teclear.
enum WaterServing {
  glass('Vaso', 250),
  bottle('Media botella', 500),
  litre('Litro', 1000);

  const WaterServing(this.label, this.millilitres);

  final String label;
  final int millilitres;

  /// Cómo se lee la cantidad. El vaso en mililitros, que es como viene en la
  /// jarra; de medio litro en adelante, en litros ("0,5 litros", "1 litro").
  String get amountLabel {
    if (millilitres < 500) return '$millilitres ml';
    final litres = millilitres / 1000;
    return '${formatLitres(litres)} ${litres == 1 ? 'litro' : 'litros'}';
  }
}

/// Cómo de exigente ha sido el día, del 1 al 5. Poner nombre a cada nivel
/// evita que la valoración dependa de lo que cada uno entienda por «3».
enum ExerciseLevel {
  none(1, 'Nada', 'Día de descanso'),
  light(2, 'Poco', 'Algo de movimiento'),
  moderate(3, 'Normal', 'Actividad moderada'),
  hard(4, 'Bastante', 'Entrenamiento serio'),
  intense(5, 'Mucho', 'Día exigente');

  const ExerciseLevel(this.value, this.label, this.description);

  final int value;
  final String label;
  final String description;

  static ExerciseLevel? fromValue(int value) {
    for (final level in ExerciseLevel.values) {
      if (level.value == value) return level;
    }
    return null;
  }
}
