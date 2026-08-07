import '../domain/food.dart';

/// Catálogo de alimentos con información nutricional. Detrás hay una API
/// pública, pero la presentación no lo sabe: eso deja cambiar de proveedor, o
/// añadir una caché local, sin tocar el diálogo de alta.
///
/// Las fuentes lo **extienden** en lugar de implementarlo: así heredan el
/// [searchStream] por defecto y solo tienen que escribir [search]. Quien de
/// verdad quiera escalonar sus resultados lo redefine.
abstract class FoodRepository {
  /// Busca alimentos cuyo nombre case con [query].
  ///
  /// Devuelve la lista vacía si no hay resultados. Lanza [FoodSearchException]
  /// si la búsqueda no se puede completar (sin red, API caída…), que es un
  /// caso distinto: uno se le cuenta al usuario como «no hay nada», el otro
  /// como «no se ha podido buscar».
  Future<List<Food>> search(String query);

  /// La misma búsqueda, pero entregando los resultados a medida que se tienen.
  ///
  /// Existe porque las fuentes no tardan lo mismo: la tabla de platos resuelve
  /// en microsegundos y la API tarda segundos —o se planta en el tiempo máximo
  /// si no hay red—. Esperar a todas para pintar convierte la búsqueda más
  /// rápida en la más lenta, así que quien pinta se suscribe y va enseñando lo
  /// que llega.
  ///
  /// Cada evento es la lista **completa** conocida hasta el momento, no un
  /// trozo: así quien escucha se limita a sustituir lo que enseña y no tiene
  /// que ir acumulando.
  ///
  /// Una fuente sola no tiene nada que escalonar, y de ahí esta implementación
  /// por defecto: un único evento con todo. Solo [CombinedFoodRepository] la
  /// redefine, que es donde hay varias esperas distintas que solapar.
  Stream<List<Food>> searchStream(String query) =>
      Stream.fromFuture(search(query));
}

/// La búsqueda no se ha podido completar. Lleva un mensaje ya redactado para
/// enseñar, porque quien lo muestra no tiene contexto para redactarlo mejor.
class FoodSearchException implements Exception {
  const FoodSearchException(this.message);

  final String message;

  @override
  String toString() => 'FoodSearchException: $message';
}

/// Catálogo fijo en memoria. Lo usan los tests y sirve de repuesto para
/// desarrollar sin red.
class InMemoryFoodRepository extends FoodRepository {
  InMemoryFoodRepository({List<Food>? seed}) : _foods = [...?seed];

  final List<Food> _foods;

  @override
  Future<List<Food>> search(String query) async {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    return _foods
        .where((f) => f.displayName.toLowerCase().contains(needle))
        .toList();
  }
}
