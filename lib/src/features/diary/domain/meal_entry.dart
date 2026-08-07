/// Momento del día en el que se registra una comida.
enum MealType {
  breakfast('Desayuno'),
  lunch('Comida'),
  dinner('Cena'),
  // Se guarda como `snack` en la base de datos desde la primera versión;
  // solo cambia la etiqueta, así que las entradas antiguas siguen valiendo.
  snack('Otros');

  const MealType(this.label);

  final String label;
}

/// Un alimento registrado en el diario.
class MealEntry {
  const MealEntry({
    required this.id,
    required this.name,
    required this.type,
    required this.calories,
    required this.date,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
  });

  /// Reconstruye una entrada desde una fila de `meal_entries`.
  factory MealEntry.fromRow(Map<String, Object?> row) {
    return MealEntry(
      id: row['id']! as String,
      name: row['name']! as String,
      type: MealType.values.byName(row['type']! as String),
      calories: row['calories']! as int,
      date: DateTime.parse(row['day']! as String),
      protein: (row['protein']! as num).toDouble(),
      carbs: (row['carbs']! as num).toDouble(),
      fat: (row['fat']! as num).toDouble(),
    );
  }

  final String id;
  final String name;
  final MealType type;
  final int calories;
  final DateTime date;
  final double protein;
  final double carbs;
  final double fat;

  Map<String, Object?> toRow() => {
    'id': id,
    'name': name,
    'type': type.name,
    'calories': calories,
    'day': dayKey(date),
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
  };

  /// Clave de día (`YYYY-MM-DD`) con la que se agrupan las entradas.
  /// Se descarta la hora: el diario solo razona en días completos.
  static String dayKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}
