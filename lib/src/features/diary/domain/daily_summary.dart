import '../../profile/domain/profile.dart';
import 'meal_entry.dart';

/// Totales del día calculados a partir de las entradas del diario.
class DailySummary {
  const DailySummary({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  factory DailySummary.fromEntries(Iterable<MealEntry> entries) {
    var calories = 0;
    var protein = 0.0;
    var carbs = 0.0;
    var fat = 0.0;
    for (final entry in entries) {
      calories += entry.calories;
      protein += entry.protein;
      carbs += entry.carbs;
      fat += entry.fat;
    }
    return DailySummary(
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
    );
  }

  static const empty = DailySummary(calories: 0, protein: 0, carbs: 0, fat: 0);

  final int calories;
  final double protein;
  final double carbs;
  final double fat;
}

/// Objetivo de cada macro en gramos.
///
/// Las cifras las resuelve el perfil: o las reparte desde el objetivo de
/// calorías, o son las que el usuario ha fijado a mano.
class MacroGoals {
  const MacroGoals({
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  factory MacroGoals.fromProfile(Profile profile) {
    return MacroGoals(
      protein: profile.proteinGoal,
      carbs: profile.carbsGoal,
      fat: profile.fatGoal,
    );
  }

  final double protein;
  final double carbs;
  final double fat;
}
