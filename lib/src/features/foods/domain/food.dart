/// Un alimento del catálogo, con su composición nutricional.
///
/// Vale igual para un producto envasado de Open Food Facts que para un plato
/// cocinado de la tabla local: la diferencia entre un dato de etiqueta y uno
/// estimado la marca [isEstimate], y por lo demás se tratan igual.
///
/// Los valores se guardan siempre **por 100 g**, que es la referencia común de
/// las dos fuentes. La cantidad que el usuario dice haber comido se aplica
/// después con [scaledTo]: así un mismo alimento sirve para cualquier ración
/// sin volver a preguntar a la API.
class Food {
  const Food({
    required this.id,
    required this.name,
    this.brand,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    this.servingGrams,
    this.isEstimate = false,
  });

  /// Código de barras del producto en Open Food Facts. Identifica el alimento
  /// dentro del catálogo; no tiene nada que ver con el id de una entrada del
  /// diario, que se genera al registrarla.
  final String id;

  final String name;

  /// Marca del producto, si la declara. Es lo que distingue dos yogures
  /// griegos que por nombre serían el mismo.
  final String? brand;

  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;

  /// Ración que declara el envase, en gramos, cuando la trae. Sirve para
  /// proponer una cantidad de partida más realista que 100 g.
  final double? servingGrams;

  /// Si los valores son una estimación en lugar de una etiqueta.
  ///
  /// Lo llevan los platos cocinados —«arroz con pollo» no tiene envase que
  /// declare nada—, y sirve para avisarlo en la interfaz: son cifras de una
  /// receta media, y quien las apunte debe saber que puede corregirlas.
  final bool isEstimate;

  /// Cantidad con la que se abre el diálogo: la ración del envase si se conoce,
  /// y si no la referencia de 100 g.
  double get defaultGrams => servingGrams ?? 100;

  /// Nombre con la marca detrás, para desempatar en la lista de resultados.
  String get displayName {
    final brand = this.brand;
    if (brand == null || brand.isEmpty) return name;
    return '$name · $brand';
  }

  /// Los macros de [grams] gramos de este alimento.
  ///
  /// Devuelve las calorías redondeadas a entero porque así las guarda el
  /// diario, y los macros con un decimal: más precisión sería falsa, ya que
  /// los propios valores de partida vienen redondeados.
  FoodPortion scaledTo(double grams) {
    final factor = grams / 100;
    return FoodPortion(
      grams: grams,
      calories: (caloriesPer100g * factor).round(),
      protein: _round1(proteinPer100g * factor),
      carbs: _round1(carbsPer100g * factor),
      fat: _round1(fatPer100g * factor),
    );
  }

  static double _round1(double value) => (value * 10).round() / 10;
}

/// La composición de una cantidad concreta de un alimento, ya escalada.
class FoodPortion {
  const FoodPortion({
    required this.grams,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final double grams;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
}
