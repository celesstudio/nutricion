import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/features/foods/data/dish_repository.dart';

void main() {
  /// Un repositorio sobre una tabla de mentira, sin tocar los assets reales.
  DishRepository repositoryWith(List<Map<String, Object?>> dishes) {
    return DishRepository(
      loadAsset: (_) async => jsonEncode({'dishes': dishes}),
    );
  }

  Map<String, Object?> dish({
    required String name,
    List<String> aka = const [],
    double serving = 300,
    double kcal = 150,
  }) {
    return {
      'name': name,
      'aka': aka,
      'serving': serving,
      'kcal': kcal,
      'protein': 10.0,
      'carbs': 20.0,
      'fat': 5.0,
    };
  }

  test('encuentra un plato por su nombre', () async {
    final repository = repositoryWith([dish(name: 'Arroz con pollo')]);

    final results = await repository.search('arroz con pollo');

    expect(results, hasLength(1));
    expect(results.single.name, 'Arroz con pollo');
  });

  test('los platos se marcan como estimados', () async {
    final repository = repositoryWith([dish(name: 'Arroz con pollo')]);

    final food = (await repository.search('arroz con pollo')).single;

    expect(food.isEstimate, isTrue);
  });

  test('la ración de la tabla es la cantidad de partida', () async {
    final repository = repositoryWith([
      dish(name: 'Arroz con pollo', serving: 350),
    ]);

    final food = (await repository.search('arroz')).single;

    expect(food.defaultGrams, 350);
  });

  test('escala la ración a partir de los valores por 100 g', () async {
    final repository = repositoryWith([
      dish(name: 'Arroz con pollo', serving: 350, kcal: 145),
    ]);

    final food = (await repository.search('arroz')).single;
    final portion = food.scaledTo(food.defaultGrams);

    expect(portion.calories, 508); // 145 * 3.5
  });

  test('encuentra sin acentos', () async {
    final repository = repositoryWith([dish(name: 'Plátano')]);

    expect(await repository.search('platano'), hasLength(1));
  });

  test('encuentra con el orden de las palabras cambiado', () async {
    final repository = repositoryWith([dish(name: 'Arroz con pollo')]);

    expect(await repository.search('pollo arroz'), hasLength(1));
  });

  test('encuentra a medio escribir', () async {
    final repository = repositoryWith([dish(name: 'Tortilla de patatas')]);

    expect(await repository.search('tortil'), hasLength(1));
  });

  test('encuentra por un nombre alternativo', () async {
    final repository = repositoryWith([
      dish(name: 'Tortilla de patatas', aka: ['tortilla española']),
    ]);

    final results = await repository.search('tortilla española');

    // Se enseña siempre el nombre principal, aunque se llegara por el alias.
    expect(results.single.name, 'Tortilla de patatas');
  });

  test('no devuelve un plato al que le falta una palabra buscada', () async {
    final repository = repositoryWith([dish(name: 'Arroz blanco cocido')]);

    // «Arroz blanco» no es «arroz con pollo», por mucho que compartan «arroz».
    expect(await repository.search('arroz con pollo'), isEmpty);
  });

  test('las palabras vacías no impiden encontrar el plato', () async {
    final repository = repositoryWith([dish(name: 'Paella de marisco')]);

    expect(await repository.search('paella de marisco'), hasLength(1));
  });

  test('el plato más ajustado va primero', () async {
    final repository = repositoryWith([
      dish(name: 'Arroz frito tres delicias'),
      dish(name: 'Paella de marisco'),
      dish(name: 'Paella'),
    ]);

    final results = await repository.search('paella');

    expect(results.first.name, 'Paella');
  });

  test('una búsqueda sin nada que ver no devuelve resultados', () async {
    final repository = repositoryWith([dish(name: 'Arroz con pollo')]);

    expect(await repository.search('hamburguesa'), isEmpty);
  });

  test('una búsqueda vacía no lee siquiera la tabla', () async {
    var reads = 0;
    final repository = DishRepository(
      loadAsset: (_) async {
        reads++;
        return jsonEncode({'dishes': <Object>[]});
      },
    );

    expect(await repository.search('   '), isEmpty);
    expect(reads, 0);
  });

  test('la tabla se lee una sola vez aunque se busque varias', () async {
    var reads = 0;
    final repository = DishRepository(
      loadAsset: (_) async {
        reads++;
        return jsonEncode({
          'dishes': [dish(name: 'Arroz con pollo')],
        });
      },
    );

    await repository.search('arroz');
    await repository.search('pollo');

    expect(reads, 1);
  });

  test('descarta las filas sin nombre o sin calorías', () async {
    final repository = repositoryWith([
      {'name': 'Sin calorías', 'serving': 100.0},
      {'kcal': 150.0, 'serving': 100.0},
      dish(name: 'Arroz con pollo'),
    ]);

    final results = await repository.search('a');

    expect(results.map((f) => f.name), ['Arroz con pollo']);
  });

  test('una tabla ilegible no rompe la búsqueda', () async {
    final repository = DishRepository(
      loadAsset: (_) async => 'esto no es json',
    );

    expect(await repository.search('arroz'), isEmpty);
  });

  test('un asset que no se puede leer no rompe la búsqueda', () async {
    final repository = DishRepository(
      loadAsset: (_) async => throw Exception('asset ausente'),
    );

    expect(await repository.search('arroz'), isEmpty);
  });

  test('el id no puede confundirse con un código de barras', () async {
    final repository = repositoryWith([dish(name: 'Arroz con pollo')]);

    final food = (await repository.search('arroz')).single;

    expect(food.id, startsWith('dish:'));
  });
}
