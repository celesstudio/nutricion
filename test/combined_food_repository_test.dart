import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/features/foods/data/combined_food_repository.dart';
import 'package:nutricion/src/features/foods/data/food_repository.dart';
import 'package:nutricion/src/features/foods/domain/food.dart';

/// Una fuente que siempre falla, para probar qué pasa cuando una se cae.
class _FailingRepository extends FoodRepository {
  _FailingRepository([this.message = 'no se ha podido buscar']);

  final String message;

  @override
  Future<List<Food>> search(String query) async =>
      throw FoodSearchException(message);
}

/// Una fuente lenta, para imitar a la API cuando no hay red: tarda y acaba
/// como se le diga.
class _SlowRepository extends FoodRepository {
  _SlowRepository({required this.delay, this.results, this.error});

  final Duration delay;
  final List<Food>? results;
  final FoodSearchException? error;

  @override
  Future<List<Food>> search(String query) async {
    await Future<void>.delayed(delay);
    if (error case final error?) throw error;
    return results ?? const [];
  }
}

void main() {
  Food food(String name) => Food(
    id: name,
    name: name,
    caloriesPer100g: 100,
    proteinPer100g: 1,
    carbsPer100g: 1,
    fatPer100g: 1,
  );

  InMemoryFoodRepository sourceWith(List<String> names) =>
      InMemoryFoodRepository(seed: [for (final name in names) food(name)]);

  test('junta los resultados de todas las fuentes', () async {
    final repository = CombinedFoodRepository([
      sourceWith(['Arroz con pollo']),
      sourceWith(['Arroz basmati']),
    ]);

    final results = await repository.search('arroz');

    expect(results.map((f) => f.name), ['Arroz con pollo', 'Arroz basmati']);
  });

  test('respeta el orden de las fuentes', () async {
    // Los platos van declarados primero, así que salen primero: es lo que hace
    // que buscar «arroz con pollo» enseñe el plato antes que los paquetes.
    final repository = CombinedFoodRepository([
      sourceWith(['Plato']),
      sourceWith(['Producto']),
    ]);

    final results = await repository.search('p');

    expect(results.first.name, 'Plato');
  });

  test('si una fuente falla se enseña lo que dieron las demás', () async {
    final repository = CombinedFoodRepository([
      sourceWith(['Arroz con pollo']),
      _FailingRepository(),
    ]);

    final results = await repository.search('arroz');

    expect(results.map((f) => f.name), ['Arroz con pollo']);
  });

  test('solo da error cuando no hay nada que enseñar', () async {
    final repository = CombinedFoodRepository([
      sourceWith(['Otra cosa']),
      _FailingRepository('la API está caída'),
    ]);

    expect(
      () => repository.search('arroz'),
      throwsA(
        isA<FoodSearchException>().having(
          (e) => e.message,
          'message',
          'la API está caída',
        ),
      ),
    );
  });

  test('sin resultados y sin fallos, la lista va vacía', () async {
    final repository = CombinedFoodRepository([
      sourceWith(['Otra cosa']),
    ]);

    expect(await repository.search('arroz'), isEmpty);
  });

  test('una búsqueda vacía no consulta ninguna fuente', () async {
    final repository = CombinedFoodRepository([_FailingRepository()]);

    // Si consultara, el fallo de la fuente saldría por aquí.
    expect(await repository.search('  '), isEmpty);
  });

  group('searchStream', () {
    test('la fuente rápida no espera a la lenta', () {
      // El caso que motivó todo esto: sin red, la API tarda en rendirse y los
      // platos locales estaban listos desde el primer momento.
      fakeAsync((async) {
        final repository = CombinedFoodRepository([
          sourceWith(['Arroz con pollo']),
          _SlowRepository(
            delay: const Duration(seconds: 8),
            error: const FoodSearchException('sin red'),
          ),
        ]);

        final seen = <List<Food>>[];
        repository.searchStream('arroz').listen(seen.add);

        // Un respiro para que resuelva la fuente local, muy por debajo de lo
        // que tarda la lenta.
        async.elapse(const Duration(milliseconds: 50));

        expect(
          seen.single.map((f) => f.name),
          ['Arroz con pollo'],
          reason: 'el plato local tiene que estar ya, sin esperar a la API',
        );
      });
    });

    test('los resultados lentos se añaden detrás', () {
      fakeAsync((async) {
        final repository = CombinedFoodRepository([
          sourceWith(['Plato']),
          _SlowRepository(
            delay: const Duration(seconds: 3),
            results: [food('Producto')],
          ),
        ]);

        final seen = <List<Food>>[];
        repository.searchStream('p').listen(seen.add);

        async.elapse(const Duration(milliseconds: 50));
        expect(seen.last.map((f) => f.name), ['Plato']);

        async.elapse(const Duration(seconds: 5));
        // El orden de las fuentes manda aunque la lenta llegue después.
        expect(seen.last.map((f) => f.name), ['Plato', 'Producto']);
      });
    });

    test('un fallo se calla si otra fuente dio resultados', () {
      fakeAsync((async) {
        final repository = CombinedFoodRepository([
          sourceWith(['Arroz con pollo']),
          _SlowRepository(
            delay: const Duration(seconds: 2),
            error: const FoodSearchException('sin red'),
          ),
        ]);

        Object? failure;
        repository
            .searchStream('arroz')
            .listen((_) {}, onError: (Object e) => failure = e);

        async.elapse(const Duration(seconds: 5));

        expect(
          failure,
          isNull,
          reason: 'con platos que enseñar, quedarse sin red no es un error',
        );
      });
    });

    test('el error llega cuando ninguna fuente dio nada', () {
      fakeAsync((async) {
        final repository = CombinedFoodRepository([
          sourceWith(['Otra cosa']),
          _FailingRepository('la API está caída'),
        ]);

        Object? failure;
        repository
            .searchStream('arroz')
            .listen((_) {}, onError: (Object e) => failure = e);

        async.elapse(const Duration(seconds: 1));

        expect(
          failure,
          isA<FoodSearchException>().having(
            (e) => e.message,
            'message',
            'la API está caída',
          ),
        );
      });
    });

    test('sin fuentes se cierra con la lista vacía', () async {
      // Si no se cortara antes de tiempo, la cuenta de pendientes no bajaría
      // nunca de cero y la búsqueda se quedaría colgada.
      expect(await CombinedFoodRepository(const []).search('arroz'), isEmpty);
    });
  });
}
