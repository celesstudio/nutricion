import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/features/diary/domain/meal_entry.dart';
import 'package:nutricion/src/features/diary/presentation/widgets/add_entry_dialog.dart';
import 'package:nutricion/src/features/foods/data/food_repository.dart';
import 'package:nutricion/src/features/foods/domain/food.dart';

void main() {
  final yogur = Food(
    id: '1',
    name: 'Yogur griego',
    brand: 'Danone',
    caloriesPer100g: 100,
    proteinPer100g: 9,
    carbsPer100g: 4,
    fatPer100g: 5,
    servingGrams: 125,
  );

  /// Monta el diálogo suelto, sin el diario detrás: lo que se prueba es el
  /// formulario, no de dónde salen las entradas.
  Future<void> pumpDialog(
    WidgetTester tester, {
    FoodRepository? foodRepository,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AddEntryDialog(
            type: MealType.lunch,
            day: DateTime(2026, 8, 6),
            foodRepository: foodRepository,
          ),
        ),
      ),
    );
  }

  /// Busca un alimento y lo elige, dejando el diálogo ya autorrellenado.
  Future<void> pickFood(WidgetTester tester, String query) async {
    // El diálogo se desplaza por dentro cuando no cabe: el botón de buscar
    // puede haber quedado fuera de vista tras rellenar el formulario.
    await tester.ensureVisible(find.text('Buscar en el catálogo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buscar en el catálogo'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, query);
    // La búsqueda espera a que se deje de teclear antes de salir a buscar.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Yogur griego').last);
    await tester.pumpAndSettle();
  }

  /// El campo cuyo rótulo es [label]. Se busca por rótulo y no por posición
  /// porque el orden cambia: la cantidad solo existe tras elegir un alimento.
  Finder field(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(TextFormField));

  /// El texto que hay ahora mismo en el campo con ese rótulo.
  String fieldValue(WidgetTester tester, String label) {
    final widget = tester.widget<TextField>(
      find.descendant(of: field(label), matching: find.byType(TextField)),
    );
    return widget.controller!.text;
  }

  testWidgets('sin catálogo el diálogo no ofrece buscar', (tester) async {
    await pumpDialog(tester);

    expect(find.text('Buscar en el catálogo'), findsNothing);
    expect(find.text('Cantidad (g)'), findsNothing);
  });

  testWidgets('elegir un alimento rellena nombre, calorías y macros', (
    tester,
  ) async {
    await pumpDialog(
      tester,
      foodRepository: InMemoryFoodRepository(seed: [yogur]),
    );

    await pickFood(tester, 'yogur');

    expect(fieldValue(tester, 'Alimento'), 'Yogur griego · Danone');
    // Se abre con la ración del envase (125 g), no con los 100 g de la ficha.
    expect(fieldValue(tester, 'Cantidad (g)'), '125');
    expect(fieldValue(tester, 'Calorías (kcal)'), '125');
    expect(fieldValue(tester, 'Prot. (g)'), '11.3');
    expect(fieldValue(tester, 'Carb. (g)'), '5');
    expect(fieldValue(tester, 'Grasa (g)'), '6.3');
  });

  testWidgets('cambiar la cantidad recalcula calorías y macros', (
    tester,
  ) async {
    await pumpDialog(
      tester,
      foodRepository: InMemoryFoodRepository(seed: [yogur]),
    );
    await pickFood(tester, 'yogur');

    await tester.enterText(field('Cantidad (g)'), '200');
    await tester.pump();

    expect(fieldValue(tester, 'Calorías (kcal)'), '200');
    expect(fieldValue(tester, 'Prot. (g)'), '18');
    expect(fieldValue(tester, 'Carb. (g)'), '8');
    expect(fieldValue(tester, 'Grasa (g)'), '10');
  });

  testWidgets('corregir un macro a mano lo protege de un cambio de cantidad', (
    tester,
  ) async {
    await pumpDialog(
      tester,
      foodRepository: InMemoryFoodRepository(seed: [yogur]),
    );
    await pickFood(tester, 'yogur');

    // El usuario sabe que su yogur lleva más grasa que la ficha.
    await tester.enterText(field('Grasa (g)'), '20');
    await tester.pump();
    // El campo de cantidad sigue ahí: deja de mandar, pero no desaparece de
    // debajo del dedo a media edición.
    expect(field('Cantidad (g)'), findsOneWidget);

    // Y después retoca la cantidad.
    await tester.enterText(field('Cantidad (g)'), '200');
    await tester.pump();

    // La corrección sigue en pie: los gramos ya no reescriben nada.
    expect(fieldValue(tester, 'Grasa (g)'), '20');
    expect(fieldValue(tester, 'Calorías (kcal)'), '125');
  });

  testWidgets('elegir otro alimento vuelve a activar el recálculo', (
    tester,
  ) async {
    await pumpDialog(
      tester,
      foodRepository: InMemoryFoodRepository(seed: [yogur]),
    );
    await pickFood(tester, 'yogur');

    // Se corrige un macro, lo que corta el recálculo…
    await tester.enterText(field('Grasa (g)'), '20');
    await tester.pump();
    // …y después se elige un alimento de nuevo.
    await pickFood(tester, 'yogur');

    await tester.enterText(field('Cantidad (g)'), '200');
    await tester.pump();

    expect(fieldValue(tester, 'Grasa (g)'), '10');
  });

  testWidgets('una cantidad a medio teclear no borra los macros', (
    tester,
  ) async {
    await pumpDialog(
      tester,
      foodRepository: InMemoryFoodRepository(seed: [yogur]),
    );
    await pickFood(tester, 'yogur');

    await tester.enterText(field('Cantidad (g)'), '');
    await tester.pump();

    expect(fieldValue(tester, 'Calorías (kcal)'), '125');
  });

  testWidgets('avisa si no hay resultados', (tester) async {
    await pumpDialog(tester, foodRepository: InMemoryFoodRepository());

    await tester.tap(find.text('Buscar en el catálogo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'nada');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.textContaining('No hemos encontrado'), findsOneWidget);
  });

  testWidgets('enseña el fallo y deja reintentar', (tester) async {
    await pumpDialog(tester, foodRepository: _FailingFoodRepository());

    await tester.tap(find.text('Buscar en el catálogo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'yogur');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Sin conexión'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });
}

class _FailingFoodRepository extends FoodRepository {
  @override
  Future<List<Food>> search(String query) async {
    throw const FoodSearchException('Sin conexión');
  }
}
