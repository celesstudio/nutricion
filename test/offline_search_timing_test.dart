import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nutricion/src/features/foods/data/combined_food_repository.dart';
import 'package:nutricion/src/features/foods/data/dish_repository.dart';
import 'package:nutricion/src/features/foods/data/open_food_facts_repository.dart';
import 'package:nutricion/src/features/foods/domain/food.dart';

/// Comprueba de punta a punta lo que se notaba sin red: que buscar en avión
/// enseñe los platos al momento en lugar de esperar a que la API se rinda.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sin red los platos locales salen al instante', () async {
    // Un cliente que se comporta como un móvil sin conexión.
    final offline = MockClient(
      (_) async => throw http.ClientException(
        'Failed host lookup: world.openfoodfacts.org',
      ),
    );

    final repository = CombinedFoodRepository([
      DishRepository(),
      OpenFoodFactsRepository(client: offline),
    ]);

    final watch = Stopwatch()..start();
    List<Food>? first;
    final firstAt = Completer<Duration>();

    repository.searchStream('arroz con pollo').listen((results) {
      if (results.isNotEmpty && !firstAt.isCompleted) {
        first = results;
        firstAt.complete(watch.elapsed);
      }
    });

    final elapsed = await firstAt.future;

    expect(first, isNotNull);
    expect(
      first!.first.name.toLowerCase(),
      contains('arroz'),
      reason: 'el plato local tiene que ser lo primero que se ve',
    );
    // Antes de esto había que esperar a que la API agotara sus reintentos.
    expect(
      elapsed,
      lessThan(const Duration(seconds: 2)),
      reason: 'los platos no pueden esperar a la API: llegó en $elapsed',
    );
  });
}
