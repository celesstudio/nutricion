/// Hacia dónde se dirige la alimentación. Fija el objetivo de calorías a
/// partir del gasto estimado: se recorta para perder peso y se amplía para
/// ganarlo.
enum NutritionGoal {
  lose('Perder peso', -0.20),
  maintain('Mantener peso', 0),
  gain('Ganar masa', 0.15);

  const NutritionGoal(this.label, this.calorieShift);

  final String label;

  /// Corrección sobre el gasto estimado, en tanto por uno.
  final double calorieShift;
}

/// De dónde salen las cifras del día.
enum GoalMode {
  /// Se deducen del peso, la altura y el objetivo elegido.
  calculated('Calculado'),

  /// Las pone el usuario a mano; las medidas dejan de intervenir.
  manual('Manual');

  const GoalMode(this.label);

  final String label;
}

/// Reparto por defecto de las calorías entre macros: 30 % proteínas, 40 %
/// carbohidratos y 30 % grasas, convertido a gramos con los factores de
/// Atwater (4 kcal/g en proteínas y carbohidratos, 9 kcal/g en grasas).
const _proteinShare = 0.30;
const _carbsShare = 0.40;
const _fatShare = 0.30;

/// Datos del usuario que condicionan el objetivo diario.
class Profile {
  const Profile({
    this.weightKg = 70,
    this.heightCm = 170,
    this.goal = NutritionGoal.maintain,
    this.goalMode = GoalMode.calculated,
    this.customCalories,
    this.customProtein,
    this.customCarbs,
    this.customFat,
  });

  /// Reconstruye el perfil desde su fila de `profile`.
  ///
  /// Las columnas de los objetivos propios pueden faltar (fila escrita por una
  /// versión anterior) o venir vacías: en ambos casos el perfil se queda en
  /// modo calculado, que es como se comportaba la app antes.
  factory Profile.fromRow(Map<String, Object?> row) {
    final mode = row['goal_mode'] as String?;
    return Profile(
      weightKg: (row['weight_kg']! as num).toDouble(),
      heightCm: (row['height_cm']! as num).toDouble(),
      goal: NutritionGoal.values.byName(row['goal']! as String),
      goalMode: mode == null
          ? GoalMode.calculated
          : GoalMode.values.byName(mode),
      customCalories: (row['custom_calories'] as num?)?.round(),
      customProtein: (row['custom_protein'] as num?)?.toDouble(),
      customCarbs: (row['custom_carbs'] as num?)?.toDouble(),
      customFat: (row['custom_fat'] as num?)?.toDouble(),
    );
  }

  /// Perfil de partida mientras el usuario no ha rellenado el suyo: medidas
  /// medianas y mantener peso. Sale un objetivo del orden de las 2000 kcal
  /// que el diario daba por supuestas antes de que la cifra viniera de aquí.
  static const initial = Profile();

  final double weightKg;
  final double heightCm;
  final NutritionGoal goal;

  /// Si las cifras del día se calculan o las pone el usuario.
  final GoalMode goalMode;

  /// Objetivos propios. Se guardan aunque el modo sea calculado, para que
  /// volver a manual recupere lo último que el usuario escribió. Mientras no
  /// haya escrito nada valen null y se parte de lo calculado.
  final int? customCalories;
  final double? customProtein;
  final double? customCarbs;
  final double? customFat;

  Map<String, Object?> toRow() => {
    'weight_kg': weightKg,
    'height_cm': heightCm,
    'goal': goal.name,
    'goal_mode': goalMode.name,
    'custom_calories': customCalories,
    'custom_protein': customProtein,
    'custom_carbs': customCarbs,
    'custom_fat': customFat,
  };

  Profile copyWith({
    double? weightKg,
    double? heightCm,
    NutritionGoal? goal,
    GoalMode? goalMode,
    int? customCalories,
    double? customProtein,
    double? customCarbs,
    double? customFat,
  }) {
    return Profile(
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      goal: goal ?? this.goal,
      goalMode: goalMode ?? this.goalMode,
      customCalories: customCalories ?? this.customCalories,
      customProtein: customProtein ?? this.customProtein,
      customCarbs: customCarbs ?? this.customCarbs,
      customFat: customFat ?? this.customFat,
    );
  }

  /// Índice de masa corporal. Solo informativo: no entra en el objetivo.
  double get bmi {
    final metres = heightCm / 100;
    return metres > 0 ? weightKg / (metres * metres) : 0;
  }

  /// Franja del IMC, con la etiqueta que se muestra junto a la cifra.
  String get bmiLabel {
    if (bmi < 18.5) return 'Bajo peso';
    if (bmi < 25) return 'Peso saludable';
    if (bmi < 30) return 'Sobrepeso';
    return 'Obesidad';
  }

  /// Si las cifras que rigen el día las ha puesto el usuario.
  bool get usesCustomGoals => goalMode == GoalMode.manual;

  /// Objetivo diario de calorías, redondeado a la decena.
  ///
  /// El gasto en reposo sale de Mifflin-St Jeor, que necesita edad y sexo;
  /// como el perfil no los pide, se toman los valores de referencia de la
  /// fórmula (30 años, varón) y el resto se deduce de peso y altura. Sobre ese
  /// gasto se aplica un factor de actividad ligera (1,4) y la corrección del
  /// objetivo elegido.
  int get calculatedCalorieGoal {
    const age = 30;
    const activity = 1.4;
    final bmr = 10 * weightKg + 6.25 * heightCm - 5 * age + 5;
    final target = bmr * activity * (1 + goal.calorieShift);
    return (target / 10).round() * 10;
  }

  /// El objetivo de calorías que rige el día: el propio si el usuario lo ha
  /// fijado, y si no el que sale de las medidas.
  int get calorieGoal {
    if (!usesCustomGoals) return calculatedCalorieGoal;
    return customCalories ?? calculatedCalorieGoal;
  }

  /// Objetivo de proteínas en gramos.
  double get proteinGoal => _macroGoal(customProtein, _proteinShare, 4);

  /// Objetivo de carbohidratos en gramos.
  double get carbsGoal => _macroGoal(customCarbs, _carbsShare, 4);

  /// Objetivo de grasas en gramos.
  double get fatGoal => _macroGoal(customFat, _fatShare, 9);

  /// Las calorías que suman los macros propios. Sirve para avisar cuando no
  /// cuadran con las calorías fijadas: el usuario decide qué corregir, la app
  /// no toca ninguna de las dos cifras por su cuenta.
  int get customMacroCalories {
    return (proteinGoal * 4 + carbsGoal * 4 + fatGoal * 9).round();
  }

  /// Un macro suelto: el valor propio si lo hay y el modo lo admite, y si no
  /// el reparto por defecto sobre el objetivo de calorías vigente.
  double _macroGoal(double? custom, double share, double kcalPerGram) {
    if (usesCustomGoals && custom != null) return custom;
    final calories = calorieGoal > 0 ? calorieGoal : 0;
    return calories * share / kcalPerGram;
  }
}
