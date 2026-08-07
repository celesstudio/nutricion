import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../domain/food.dart';
import 'food_repository.dart';

/// Catálogo de platos cocinados, leído de una tabla que viaja dentro de la app
/// (`assets/data/dishes.json`).
///
/// Existe porque Open Food Facts es un catálogo de *productos envasados*: allí
/// hay yogures y paquetes de arroz, pero no «arroz con pollo». Quien apunta lo
/// que come no piensa en códigos de barras, piensa en platos, y buscar uno en
/// la API devuelve o nada o una lata que no es lo que se comió.
///
/// Lo que se devuelve es una estimación: un plato casero cambia con la mano de
/// quien cocina. Por eso [Food.isEstimate] va marcado, la interfaz lo dice, y
/// la cantidad y los macros siguen siendo editables. Vale mucho más un número
/// aproximado que se corrige que un hueco en blanco.
///
/// Sin red y sin coste: la tabla es un asset, así que esto funciona en avión.
class DishRepository extends FoodRepository {
  DishRepository({Future<String> Function(String)? loadAsset})
    : _loadAsset = loadAsset ?? rootBundle.loadString;

  /// Cómo se lee la tabla. Se inyecta para que los tests no dependan de los
  /// assets empaquetados.
  final Future<String> Function(String) _loadAsset;

  static const assetPath = 'assets/data/dishes.json';

  /// Cuántos platos devolver como mucho. La lista se ordena por parecido, así
  /// que a partir de aquí ya solo hay ruido.
  static const _maxResults = 12;

  /// La tabla ya leída. Se guarda la *promesa*, no la lista: así dos búsquedas
  /// seguidas al abrir el diálogo comparten una sola lectura en lugar de leer el
  /// asset dos veces en paralelo.
  Future<List<_Dish>>? _dishes;

  @override
  Future<List<Food>> search(String query) async {
    final needle = _normalize(query);
    if (needle.isEmpty) return const [];

    final dishes = await _load();

    // Se puntúa cada plato y se descartan los que no llegan a parecerse. Sin
    // este corte, una búsqueda cualquiera devolvería la tabla entera ordenada.
    final scored = <({_Dish dish, double score})>[];
    for (final dish in dishes) {
      final score = dish.score(needle);
      if (score > 0) scored.add((dish: dish, score: score));
    }

    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      // A igual parecido, el nombre más corto primero: «Pan blanco» antes que
      // «Bocadillo de jamón serrano» cuando se busca «pan».
      if (byScore != 0) return byScore;
      return a.dish.name.length.compareTo(b.dish.name.length);
    });

    return [for (final entry in scored.take(_maxResults)) entry.dish.toFood()];
  }

  Future<List<_Dish>> _load() {
    return _dishes ??= _loadAsset(assetPath).then(_parse).catchError((
      Object _,
    ) {
      // Si el asset falta o está roto no hay nada que reintentar, pero
      // tampoco es motivo para tumbar la búsqueda entera: el buscador
      // combinado sigue teniendo la API detrás. Se olvida la promesa fallida
      // para que un fallo puntual de lectura no quede cacheado para siempre.
      _dishes = null;
      return <_Dish>[];
    });
  }

  static List<_Dish> _parse(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) return const [];
    final entries = decoded['dishes'];
    if (entries is! List) return const [];

    final dishes = <_Dish>[];
    for (final entry in entries) {
      if (entry is! Map<String, Object?>) continue;
      final dish = _Dish.fromJson(entry);
      if (dish != null) dishes.add(dish);
    }
    return dishes;
  }

  /// Deja el texto en una forma comparable: sin mayúsculas, sin acentos, sin
  /// signos y con un solo espacio entre palabras.
  ///
  /// Los acentos se quitan porque en el móvil se escriben a medias: quien
  /// busca «platano» espera encontrar «Plátano».
  static String _normalize(String raw) {
    final lower = raw.toLowerCase().trim();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final char = String.fromCharCode(rune);
      final plain = _accents[char] ?? char;
      // Todo lo que no sea letra o número pasa a ser separador: así «arroz
      // con pollo,» y «arroz con pollo» son la misma búsqueda.
      buffer.write(RegExp(r'[a-z0-9]').hasMatch(plain) ? plain : ' ');
    }
    return buffer.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  static const _accents = {
    'á': 'a',
    'à': 'a',
    'ä': 'a',
    'â': 'a',
    'é': 'e',
    'è': 'e',
    'ë': 'e',
    'ê': 'e',
    'í': 'i',
    'ì': 'i',
    'ï': 'i',
    'î': 'i',
    'ó': 'o',
    'ò': 'o',
    'ö': 'o',
    'ô': 'o',
    'ú': 'u',
    'ù': 'u',
    'ü': 'u',
    'û': 'u',
    'ñ': 'n',
    'ç': 'c',
  };
}

/// Una fila de la tabla de platos, ya validada.
class _Dish {
  const _Dish({
    required this.name,
    required this.terms,
    required this.serving,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  static _Dish? fromJson(Map<String, Object?> json) {
    final name = json['name'];
    final kcal = _number(json['kcal']);
    // Sin nombre o sin calorías la fila no sirve para nada: es justo lo que se
    // va a enseñar y lo que se va a autorrellenar.
    if (name is! String || name.trim().isEmpty || kcal == null) return null;

    final aka = json['aka'];
    return _Dish(
      name: name.trim(),
      // El nombre entra también como término de búsqueda, junto a sus formas
      // alternativas: para buscar da igual cuál de las dos se escribiera.
      terms: {
        DishRepository._normalize(name),
        if (aka is List)
          for (final alias in aka)
            if (alias is String) DishRepository._normalize(alias),
      }..removeWhere((term) => term.isEmpty),
      serving: _number(json['serving']) ?? 100,
      kcal: kcal,
      protein: _number(json['protein']) ?? 0,
      carbs: _number(json['carbs']) ?? 0,
      fat: _number(json['fat']) ?? 0,
    );
  }

  final String name;

  /// Nombre y sinónimos, ya normalizados. Es contra esto contra lo que se
  /// busca.
  final Set<String> terms;

  final double serving;
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;

  Food toFood() => Food(
    // El identificador lleva prefijo para no chocar nunca con un código de
    // barras de Open Food Facts cuando ambas fuentes se mezclan en la
    // misma lista.
    id: 'dish:${DishRepository._normalize(name)}',
    name: name,
    caloriesPer100g: kcal,
    proteinPer100g: protein,
    carbsPer100g: carbs,
    fatPer100g: fat,
    servingGrams: serving,
    isEstimate: true,
  );

  /// Cuánto se parece este plato a lo buscado. 0 significa «no es esto».
  ///
  /// Se puntúa por palabras y no por la frase entera porque así «pollo arroz»,
  /// «arroz con pollo» y «arroz pollo» encuentran lo mismo: al escribir en el
  /// móvil nadie respeta el orden ni las preposiciones.
  double score(String needle) {
    var best = 0.0;
    for (final term in terms) {
      final score = _scoreTerm(needle, term);
      if (score > best) best = score;
    }
    return best;
  }

  static double _scoreTerm(String needle, String term) {
    // Coincidencia exacta: no hay nada mejor, y se premia para que quede
    // arriba del todo.
    if (needle == term) return 1000;

    final termWords = term.split(' ');

    // Basta con que la palabra buscada sea el principio de una del plato. Eso
    // hace que «pol» encuentre «pollo» mientras se escribe, y que «tortillas»
    // no falle por el plural... siempre que el plural esté del lado del plato;
    // por eso se mira en las dos direcciones.
    bool appears(String word) => termWords.any(
      (termWord) => termWord.startsWith(word) || word.startsWith(termWord),
    );

    var matched = 0;
    for (final word in needle.split(' ')) {
      if (appears(word)) {
        matched++;
      } else if (!_stopWords.contains(word)) {
        // Una palabra con contenido que no aparece descarta el plato: quien
        // escribe «arroz con pollo» no quiere «arroz blanco». Las vacías se
        // perdonan, para que «con», «de» o «a la» no rompan la búsqueda.
        return 0;
      }
    }
    if (matched == 0) return 0;

    // Entre los que encajan, gana el que menos palabras sobrantes tiene: si se
    // busca «paella», «Paella de marisco» va antes que «Arroz frito tres
    // delicias» aunque ambos casen.
    return 100 + matched * 10 - (termWords.length - matched).toDouble();
  }

  /// Palabras que no distinguen un plato de otro. Se ignoran al exigir que
  /// todo lo buscado aparezca.
  static const _stopWords = {
    'con',
    'de',
    'del',
    'la',
    'el',
    'los',
    'las',
    'a',
    'al',
    'y',
    'en',
    'un',
    'una',
    'unos',
    'unas',
  };

  static double? _number(Object? value) {
    if (value is num) return value.isFinite ? value.toDouble() : null;
    if (value is String) {
      final parsed = double.tryParse(value.replaceAll(',', '.'));
      return (parsed != null && parsed.isFinite) ? parsed : null;
    }
    return null;
  }
}
