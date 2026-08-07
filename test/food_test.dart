import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/features/foods/domain/food.dart';

void main() {
  Food food({
    double calories = 100,
    double protein = 10,
    double carbs = 20,
    double fat = 5,
    double? servingGrams,
  }) {
    return Food(
      id: '1',
      name: 'Alimento',
      caloriesPer100g: calories,
      proteinPer100g: protein,
      carbsPer100g: carbs,
      fatPer100g: fat,
      servingGrams: servingGrams,
    );
  }

  test('a 100 g deja los valores tal cual', () {
    final portion = food().scaledTo(100);

    expect(portion.calories, 100);
    expect(portion.protein, 10);
    expect(portion.carbs, 20);
    expect(portion.fat, 5);
  });

  test('escala calorías y macros a la cantidad pedida', () {
    final portion = food(
      calories: 97,
      protein: 9,
      carbs: 3.6,
      fat: 5,
    ).scaledTo(125);

    expect(portion.calories, 121); // 97 * 1.25 = 121.25
    expect(portion.protein, 11.3); // 9 * 1.25 = 11.25
    expect(portion.carbs, 4.5);
    expect(portion.fat, 6.3); // 5 * 1.25 = 6.25
  });

  test('escala por debajo de 100 g', () {
    final portion = food(calories: 200, protein: 30).scaledTo(50);

    expect(portion.calories, 100);
    expect(portion.protein, 15);
  });

  test('una cantidad de cero deja todo a cero', () {
    final portion = food().scaledTo(0);

    expect(portion.calories, 0);
    expect(portion.protein, 0);
  });

  test('la cantidad de partida es la ración del envase si la hay', () {
    expect(food(servingGrams: 125).defaultGrams, 125);
  });

  test('sin ración declarada, la cantidad de partida son 100 g', () {
    expect(food().defaultGrams, 100);
  });

  test('el nombre lleva la marca detrás para desempatar', () {
    const withBrand = Food(
      id: '1',
      name: 'Yogur griego',
      brand: 'Danone',
      caloriesPer100g: 97,
      proteinPer100g: 9,
      carbsPer100g: 3.6,
      fatPer100g: 5,
    );

    expect(withBrand.displayName, 'Yogur griego · Danone');
  });

  test('sin marca el nombre va solo', () {
    expect(food().displayName, 'Alimento');
  });
}
