import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nutricion/src/features/foods/data/food_repository.dart';
import 'package:nutricion/src/features/foods/data/open_food_facts_repository.dart';

void main() {
  /// Un repositorio que responde siempre lo mismo, sin salir a la red.
  OpenFoodFactsRepository repositoryReturning(Object body, {int status = 200}) {
    final encoded = body is String ? body : jsonEncode(body);
    return OpenFoodFactsRepository(
      client: MockClient((_) async {
        // Se responde en bytes UTF-8 a propósito: es como llega de verdad, y
        // así el test cubre la decodificación de los acentos.
        return http.Response.bytes(utf8.encode(encoded), status);
      }),
    );
  }

  Map<String, Object?> product({
    String code = '1',
    String name = 'Yogur griego',
    Map<String, Object?>? nutriments,
  }) {
    return {
      'code': code,
      'product_name': name,
      'brands': 'Danone',
      'nutriments':
          nutriments ??
          {
            'energy-kcal_100g': 97,
            'proteins_100g': 9.0,
            'carbohydrates_100g': 3.6,
            'fat_100g': 5.0,
          },
    };
  }

  test('convierte un producto en alimento', () async {
    final repository = repositoryReturning({
      'products': [product()],
    });

    final foods = await repository.search('yogur');

    expect(foods, hasLength(1));
    final food = foods.single;
    expect(food.id, '1');
    expect(food.name, 'Yogur griego');
    expect(food.brand, 'Danone');
    expect(food.caloriesPer100g, 97);
    expect(food.proteinPer100g, 9.0);
  });

  test('una búsqueda vacía no llega a consultar la API', () async {
    final repository = OpenFoodFactsRepository(
      client: MockClient((_) async => fail('no debería llamar a la API')),
    );

    expect(await repository.search('   '), isEmpty);
  });

  test('prefiere el nombre en español cuando lo trae', () async {
    final repository = repositoryReturning({
      'products': [
        {...product(name: 'Greek yogurt'), 'product_name_es': 'Yogur griego'},
      ],
    });

    expect((await repository.search('yogur')).single.name, 'Yogur griego');
  });

  test('conserva los acentos', () async {
    final repository = repositoryReturning({
      'products': [product(name: 'Melocotón en almíbar')],
    });

    expect(
      (await repository.search('melocoton')).single.name,
      'Melocotón en almíbar',
    );
  });

  test('convierte los kilojulios a kilocalorías si faltan las kcal', () async {
    final repository = repositoryReturning({
      'products': [
        product(nutriments: {'energy-kj_100g': 418.4, 'proteins_100g': 5}),
      ],
    });

    // Sin exigir el entero exacto: dividir por 4.184 deja la coma flotante a
    // un pelo de 100, y esa diferencia se pierde al redondear para mostrarla.
    expect(
      (await repository.search('x')).single.caloriesPer100g,
      closeTo(100, 0.001),
    );
  });

  test('descarta los productos sin calorías', () async {
    final repository = repositoryReturning({
      'products': [
        product(nutriments: {'proteins_100g': 9}),
        product(code: '2'),
      ],
    });

    expect((await repository.search('x')).map((f) => f.id), ['2']);
  });

  test('descarta los productos sin nombre', () async {
    final repository = repositoryReturning({
      'products': [
        {
          'code': '1',
          'nutriments': {'energy-kcal_100g': 97},
        },
        product(code: '2'),
      ],
    });

    expect((await repository.search('x')).map((f) => f.id), ['2']);
  });

  test('da por cero los macros que falten', () async {
    final repository = repositoryReturning({
      'products': [
        product(nutriments: {'energy-kcal_100g': 97, 'proteins_100g': 9}),
      ],
    });

    final food = (await repository.search('x')).single;
    expect(food.proteinPer100g, 9);
    expect(food.carbsPer100g, 0);
    expect(food.fatPer100g, 0);
  });

  test('acepta los números que llegan como cadena', () async {
    final repository = repositoryReturning({
      'products': [
        product(nutriments: {'energy-kcal_100g': '97', 'proteins_100g': '9,5'}),
      ],
    });

    final food = (await repository.search('x')).single;
    expect(food.caloriesPer100g, 97);
    expect(food.proteinPer100g, 9.5);
  });

  test('ignora las raciones absurdas', () async {
    final repository = repositoryReturning({
      'products': [
        {...product(code: '1'), 'serving_quantity': 0},
        {...product(code: '2'), 'serving_quantity': 99999},
        {...product(code: '3'), 'serving_quantity': 125},
      ],
    });

    final foods = await repository.search('x');
    expect(foods[0].servingGrams, isNull);
    expect(foods[1].servingGrams, isNull);
    expect(foods[2].servingGrams, 125);
  });

  test('avisa cuando la API responde con error', () async {
    final repository = repositoryReturning({}, status: 503);

    expect(
      () => repository.search('yogur'),
      throwsA(isA<FoodSearchException>()),
    );
  });

  test('reintenta los 503 pasajeros y devuelve lo del intento bueno', () async {
    // El buscador de Open Food Facts alterna 503 y 200 sin patrón; esto imita
    // justo eso: falla la primera y responde bien a la segunda.
    var calls = 0;
    final repository = OpenFoodFactsRepository(
      client: MockClient((_) async {
        calls++;
        if (calls == 1) return http.Response('', 503);
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'products': [product()],
            }),
          ),
          200,
        );
      }),
    );

    final foods = await repository.search('yogur');

    expect(calls, 2);
    expect(foods.single.name, 'Yogur griego');
  });

  test('se rinde si los 503 no cesan', () async {
    var calls = 0;
    final repository = OpenFoodFactsRepository(
      client: MockClient((_) async {
        calls++;
        return http.Response('', 503);
      }),
    );

    await expectLater(
      repository.search('yogur'),
      throwsA(isA<FoodSearchException>()),
    );
    expect(calls, 4);
  });

  test('no reintenta un 4xx, que daría lo mismo', () async {
    var calls = 0;
    final repository = OpenFoodFactsRepository(
      client: MockClient((_) async {
        calls++;
        return http.Response('', 404);
      }),
    );

    await expectLater(
      repository.search('yogur'),
      throwsA(isA<FoodSearchException>()),
    );
    expect(calls, 1);
  });

  test('reintenta también los cortes de red', () async {
    var calls = 0;
    final repository = OpenFoodFactsRepository(
      client: MockClient((_) async {
        calls++;
        if (calls == 1) throw const SocketExceptionStub();
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'products': [product()],
            }),
          ),
          200,
        );
      }),
    );

    expect((await repository.search('yogur')), hasLength(1));
    expect(calls, 2);
  });

  test('avisa cuando no hay red', () async {
    final repository = OpenFoodFactsRepository(
      client: MockClient((_) async => throw const SocketExceptionStub()),
    );

    expect(
      () => repository.search('yogur'),
      throwsA(isA<FoodSearchException>()),
    );
  });

  test('sin conexión se rinde al primer intento', () async {
    // El arreglo de la espera larga sin red: si no hay salida a internet,
    // insistir cuatro veces solo alarga el fallo. Así falla ya y el buscador
    // combinado puede seguir enseñando los platos locales.
    var calls = 0;
    final repository = OpenFoodFactsRepository(
      client: MockClient((_) async {
        calls++;
        throw http.ClientException(
          'Failed host lookup: world.openfoodfacts.org',
        );
      }),
    );

    await expectLater(
      repository.search('yogur'),
      throwsA(isA<FoodSearchException>()),
    );
    expect(calls, 1, reason: 'sin red no se reintenta');
  });

  test('la búsqueda entera no se pasa del tiempo máximo', () {
    // Una API que nunca contesta. Antes eran cuatro intentos de 12 s: casi
    // un minuto mirando el indicador. Ahora hay un tope para todo.
    fakeAsync((async) {
      final repository = OpenFoodFactsRepository(
        client: MockClient((_) => Completer<http.Response>().future),
      );

      Object? failure;
      var done = false;
      repository
          .search('yogur')
          .then<void>((_) => done = true)
          .catchError((Object e) {
            failure = e;
            done = true;
          });

      async.elapse(const Duration(seconds: 9));

      expect(done, isTrue, reason: 'a los 8 s tiene que haberse rendido ya');
      expect(failure, isA<FoodSearchException>());
    });
  });

  test('avisa cuando la respuesta no es JSON', () async {
    final repository = repositoryReturning('<html>vaya</html>');

    expect(
      () => repository.search('yogur'),
      throwsA(isA<FoodSearchException>()),
    );
  });

  test('devuelve vacío si la respuesta no trae productos', () async {
    final repository = repositoryReturning({'count': 0});

    expect(await repository.search('yogur'), isEmpty);
  });

  test('soporta una lista de productos vacía', () async {
    final repository = repositoryReturning({'products': <Object?>[]});

    expect(await repository.search('yogur'), isEmpty);
  });
}

/// Un fallo de red cualquiera. No hace falta que sea un `SocketException` de
/// verdad: al repositorio le da igual el tipo, atrapa todo lo que salga mal.
class SocketExceptionStub implements Exception {
  const SocketExceptionStub();
}
