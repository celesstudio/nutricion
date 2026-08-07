import 'dart:async';

import '../domain/food.dart';
import 'food_repository.dart';

/// Busca en varios catálogos a la vez y devuelve una sola lista.
///
/// El orden de [sources] es el orden en que se enseñan los resultados, y por
/// eso importa: delante van los platos cocinados, detrás los productos
/// envasados. Quien escribe «arroz con pollo» está describiendo lo que ha
/// comido, no buscando un paquete, y encontrar primero el plato es lo que hace
/// que la app se sienta humana; los productos con marca siguen ahí debajo para
/// cuando de verdad se busca uno.
///
/// Un fallo de una fuente no tumba la búsqueda: si la tabla local responde y
/// la API está caída, se enseña la tabla. Solo se da error cuando **todas**
/// fallan, porque solo entonces no hay nada que enseñar.
class CombinedFoodRepository extends FoodRepository {
  CombinedFoodRepository(this.sources);

  final List<FoodRepository> sources;

  @override
  Future<List<Food>> search(String query) async {
    // El resultado final de [searchStream] es justo lo que devolvía esto
    // antes: la lista de todas las fuentes ya cerradas. Se deja porque hay
    // quien solo quiere el total y no le sirve de nada ir pintando.
    if (query.trim().isEmpty) return const [];
    return searchStream(query).last;
  }

  /// Enseña lo que va llegando en vez de esperar a la fuente más lenta.
  ///
  /// Sin esto, buscar sin red tardaba lo que tardase la API en rendirse
  /// —decenas de segundos— aunque la tabla de platos tuviera la respuesta
  /// lista desde el primer instante. Ahora el plato aparece ya y los productos
  /// envasados se suman debajo cuando llegan.
  ///
  /// El orden de [sources] se respeta pase lo que pase: una fuente que
  /// responde antes no se cuela por delante, solo aparece antes. Por eso los
  /// resultados se guardan en un hueco fijo por fuente y se reconstruye la
  /// lista en cada evento; si no, la lista bailaría bajo el dedo justo cuando
  /// el usuario va a tocar una fila.
  @override
  Stream<List<Food>> searchStream(String query) {
    if (query.trim().isEmpty) return Stream.value(const []);
    // Sin fuentes no hay nada que esperar, y la cuenta de pendientes nunca
    // llegaría a cero porque no hay respuesta que la baje.
    if (sources.isEmpty) return Stream.value(const []);

    final controller = StreamController<List<Food>>();

    // Un hueco por fuente, en su orden declarado.
    final slots = List<List<Food>>.filled(sources.length, const []);
    final errors = List<FoodSearchException?>.filled(sources.length, null);
    var pending = sources.length;

    List<Food> flattened() => [for (final slot in slots) ...slot];

    void finishIfDone() {
      if (pending > 0) return;

      final results = flattened();
      // Sin resultados, un fallo deja de ser un detalle y pasa a ser la
      // explicación: hay que distinguir «no existe» de «no se ha podido
      // buscar». Con resultados el fallo se calla, que es lo que permite
      // buscar en avión y ver los platos sin un error encima.
      if (results.isEmpty) {
        for (final error in errors) {
          if (error != null) {
            controller.addError(error);
            controller.close();
            return;
          }
        }
        // Ninguna fuente falló y ninguna encontró nada: hay que emitir la
        // lista vacía para que quien escucha sepa distinguirlo de «aún
        // buscando».
        controller.add(const []);
      }
      controller.close();
    }

    for (var i = 0; i < sources.length; i++) {
      final index = i;
      sources[index]
          .search(query)
          .then((results) {
            if (controller.isClosed) return;
            slots[index] = results;
            pending--;
            // Solo se emite si esta fuente aportó algo. Una fuente vacía no
            // cambia lo que se ve, y un evento idéntico al anterior solo
            // provoca un repintado de más.
            if (results.isNotEmpty) controller.add(flattened());
            finishIfDone();
          })
          .catchError((Object e) {
            if (controller.isClosed) return;
            errors[index] = e is FoodSearchException
                ? e
                : FoodSearchException('No se ha podido buscar. $e');
            pending--;
            finishIfDone();
          });
    }

    return controller.stream;
  }
}
