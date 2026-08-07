import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/features/foods/data/dish_repository.dart';

/// Pruebas contra la tabla de platos de verdad, no contra una de mentira.
///
/// Lo que se comprueba aquí no es el algoritmo —de eso va
/// `dish_repository_test.dart`— sino que la tabla que se publica responde a lo
/// que la gente escribe. Un plato mal escrito o sin sinónimos no rompe ningún
/// test de unidad, pero deja al usuario sin resultados.
void main() {
  /// Lee el asset del disco. En un test no hay `rootBundle` cargado con los
  /// assets empaquetados, así que se va al fichero directamente: es el mismo
  /// que acaba dentro de la app.
  DishRepository realTable() =>
      DishRepository(loadAsset: (path) => File(path).readAsString());

  test('la tabla publicada es JSON válido y tiene platos de sobra', () {
    final decoded = jsonDecode(
      File(DishRepository.assetPath).readAsStringSync(),
    );

    expect(decoded, isA<Map<String, Object?>>());
    final dishes = (decoded as Map<String, Object?>)['dishes'];
    expect(dishes, isA<List<Object?>>());
    // El suelo protege contra un borrado accidental de media tabla, no marca
    // un objetivo: la cobertura de verdad la miden las consultas de abajo.
    expect((dishes! as List).length, greaterThan(200));
  });

  test('ninguna fila de la tabla se descarta al leerla', () async {
    final decoded =
        jsonDecode(File(DishRepository.assetPath).readAsStringSync())
            as Map<String, Object?>;
    final declared = (decoded['dishes']! as List).length;

    // Se busca por una letra que aparece en todos los nombres... no la hay, así
    // que se cuenta a través de los nombres declarados uno a uno.
    final repository = realTable();
    var found = 0;
    for (final entry in decoded['dishes']! as List) {
      final name = (entry as Map<String, Object?>)['name']! as String;
      final results = await repository.search(name);
      if (results.any((food) => food.name == name)) found++;
    }

    expect(
      found,
      declared,
      reason:
          'hay platos que no se encuentran ni '
          'buscándolos por su nombre exacto',
    );
  });

  /// Lo que escribiría alguien apuntando lo que ha comido, y el plato que
  /// espera ver el primero.
  const queries = {
    'arroz con pollo': 'Arroz con pollo',
    'pollo con arroz': 'Arroz con pollo',
    'paella': 'Paella de marisco',
    'tortilla de patatas': 'Tortilla de patatas',
    'tortilla española': 'Tortilla de patatas',
    'lentejas': 'Lentejas guisadas',
    'macarrones con tomate': 'Pasta con tomate',
    'espaguetis carbonara': 'Espaguetis carbonara',
    'pizza': 'Pizza margarita',
    'hamburguesa': 'Hamburguesa completa',
    'pechuga de pollo': 'Pollo a la plancha',
    'huevo frito': 'Huevos fritos',
    'platano': 'Plátano',
    'yogur griego': 'Yogur griego',
    'ensaladilla': 'Ensaladilla rusa',
    'cocido': 'Cocido madrileño',
    'gazpacho': 'Gazpacho',
    'sushi': 'Sushi variado',
    'papas fritas': 'Patatas fritas',
    'cafe con leche': 'Café con leche',
    // Fruta y verdura sueltas, que es media libreta de cualquiera.
    'kiwi': 'Kiwi',
    'aguacate': 'Aguacate',
    'brocoli': 'Brócoli',
    'champinones': 'Champiñones',
    'judias verdes': 'Judías verdes',
    // Pescado y marisco.
    'gambas': 'Gambas a la plancha',
    'bacalao': 'Bacalao al horno',
    'calamares': 'Calamares a la romana',
    // Embutidos y proteína.
    'bacon': 'Bacon',
    'chorizo': 'Chorizo',
    'solomillo': 'Solomillo a la plancha',
    'filete de pavo': 'Pavo a la plancha',
    'tofu': 'Tofu a la plancha',
    // Postres y bollería.
    'flan': 'Flan de huevo',
    'churros': 'Churros',
    'croissant': 'Croissant',
    'arroz con leche': 'Arroz con leche',
    // Salsas y grasas, que se cuelan en todo y nadie apunta.
    'mantequilla': 'Mantequilla',
    'mayonesa': 'Mayonesa',
    'nutella': 'Crema de cacao',
    // Bebidas.
    'cafe solo': 'Café solo',
    'agua': 'Agua',
    'cocacola zero': 'Refresco sin azúcar',
    'gin tonic': 'Combinado con refresco',
    // Cocina de fuera, que también se come.
    'kebab': 'Kebab de carne',
    'ramen': 'Ramen',
    'hummus': 'Hummus',
    'guacamole': 'Guacamole',
  };

  for (final entry in queries.entries) {
    test('«${entry.key}» encuentra ${entry.value}', () async {
      final results = await realTable().search(entry.key);

      expect(results, isNotEmpty, reason: 'sin resultados para «${entry.key}»');
      expect(results.first.name, entry.value);
    });
  }

  test('un plato de la tabla trae un estimado con su ración', () async {
    final food = (await realTable().search('arroz con pollo')).first;

    expect(food.isEstimate, isTrue);
    expect(food.defaultGrams, greaterThan(0));

    final portion = food.scaledTo(food.defaultGrams);
    // Un plato de arroz con pollo ronda las 500 kcal. El margen es ancho a
    // propósito: se comprueba que la cifra es de un plato de verdad, no que
    // acierte al kilocaloría.
    expect(portion.calories, inInclusiveRange(300, 800));
    expect(portion.protein, greaterThan(0));
  });

  test('no hay dos platos con el mismo nombre', () {
    final decoded =
        jsonDecode(File(DishRepository.assetPath).readAsStringSync())
            as Map<String, Object?>;

    final names = [
      for (final entry in decoded['dishes']! as List)
        (entry as Map<String, Object?>)['name']! as String,
    ];

    expect(names.toSet(), hasLength(names.length));
  });
}
