import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/food.dart';
import 'food_repository.dart';

/// Catálogo respaldado por Open Food Facts (https://openfoodfacts.org), una
/// base de datos abierta de productos alimentarios.
///
/// Se eligió por dos razones prácticas: no pide clave de API —así la app no
/// tiene que guardar secretos ni registrarse en ningún sitio— y su cobertura
/// de productos españoles es buena, que es lo que se busca aquí.
///
/// La contrapartida es que los datos los mantiene la comunidad: hay fichas
/// incompletas. Por eso [_parseFood] descarta sin miramientos todo lo que no
/// traiga nombre y calorías; mejor enseñar menos resultados que rellenar el
/// formulario con ceros que el usuario daría por buenos.
class OpenFoodFactsRepository extends FoodRepository {
  OpenFoodFactsRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  static const _host = 'world.openfoodfacts.org';
  static const _path = '/cgi/search.pl';

  /// Cuántos resultados pedir. Suficientes para que el alimento buscado
  /// aparezca aun descartando fichas incompletas, sin llenar la pantalla.
  static const _pageSize = 25;

  /// Solo los campos que se usan. La ficha completa de un producto es enorme
  /// (cientos de claves) y aquí se leen cinco: pedirlas recortadas hace la
  /// respuesta mucho más ligera, que se nota en datos móviles.
  static const _fields =
      'code,product_name,product_name_es,brands,nutriments,serving_quantity';

  /// Open Food Facts pide identificarse en la cabecera para poder distinguir
  /// el tráfico de cada app. Es parte de sus condiciones de uso.
  static const _userAgent = 'Nutricion/1.0 (Flutter app)';

  /// Tiempo máximo de un intento suelto.
  ///
  /// Bajó de 12 a 5 s al ponerle un presupuesto total a la búsqueda
  /// ([_deadline]): con 12 no cabía ni un reintento dentro del presupuesto, y
  /// una petición que tarda más de 5 s tampoco va a llegar a tiempo de servir
  /// para algo.
  static const _timeout = Duration(seconds: 5);

  /// Lo que puede durar la búsqueda entera, reintentos y esperas incluidos.
  ///
  /// Es el arreglo de lo que se notaba sin red: antes cada intento se llevaba
  /// sus 12 s y con cuatro intentos la búsqueda podía estar ~50 s sin
  /// contestar. Ahora, pase lo que pase, a los 8 s se corta y se responde con
  /// lo que haya —normalmente el error, y el buscador combinado enseña
  /// mientras tanto los platos locales, que ya estaban desde el principio.
  ///
  /// 8 s da margen a un reintento completo en una conexión mala sin que la
  /// espera deje de leerse como «esto va lento» y pase a «esto no funciona».
  static const _deadline = Duration(seconds: 8);

  /// Intentos por búsqueda, el primero incluido.
  ///
  /// El buscador de Open Food Facts devuelve 503 de vez en cuando, sin patrón
  /// y aunque se espacien las peticiones: es su servidor, no una cuota nuestra.
  /// Midiéndolo, una consulta cualquiera falla en torno a una de cada cuatro
  /// veces, y como los fallos son independientes hacen falta cuatro intentos
  /// para que colarse entero sea raro (unas 3 de cada 1000 búsquedas). Con
  /// tres todavía se escapaba alguna, que es como se vio esto.
  ///
  /// Este tope solo cuenta para los fallos que puede arreglar insistir; sin
  /// red no se gasta ni uno. Ver [_get].
  static const _attempts = 4;

  /// Espera tras el primer fallo; los siguientes esperan 500 y 750 ms, para no
  /// insistir a ritmo fijo si el servidor está de verdad saturado. En el peor
  /// caso son 1,5 s de esperas, que con el indicador ya en pantalla se lee
  /// como una búsqueda lenta y no como un fallo.
  static const _retryBackoff = Duration(milliseconds: 250);

  @override
  Future<List<Food>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final uri = Uri.https(_host, _path, {
      'search_terms': trimmed,
      'json': '1',
      'page_size': '$_pageSize',
      'fields': _fields,
      // Ordenar por popularidad sube los productos que de verdad se compran;
      // sin esto los primeros resultados suelen ser fichas marginales.
      'sort_by': 'popularity_key',
      // Sesga la búsqueda hacia el catálogo español, que es el que le sirve
      // a esta app. No excluye el resto: solo lo baja en la lista.
      'countries_tags_en': 'spain',
    });

    final response = await _get(uri);

    final Object? decoded;
    try {
      // El cuerpo se decodifica como UTF-8 a mano: la API no siempre declara
      // el juego de caracteres, y sin esto los acentos llegan rotos.
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw const FoodSearchException(
        'La respuesta del buscador no se ha entendido.',
      );
    }

    if (decoded is! Map<String, Object?>) return const [];
    final products = decoded['products'];
    if (products is! List) return const [];

    final foods = <Food>[];
    for (final product in products) {
      if (product is! Map<String, Object?>) continue;
      final food = _parseFood(product);
      if (food != null) foods.add(food);
    }
    return foods;
  }

  /// Pide la búsqueda, reintentando los fallos pasajeros. Ver [_attempts].
  ///
  /// Qué se reintenta y qué no:
  ///
  ///  - **5xx**: sí. Es el servidor teniendo un mal momento y a la siguiente
  ///    suele contestar; para eso están los [_attempts].
  ///  - **4xx**: no. La petición está mal formada y repetirla daría lo mismo.
  ///  - **Sin red** ([SocketException]): no. Si el móvil no tiene conexión, no
  ///    la va a tener 250 ms después; insistir cuatro veces solo alarga la
  ///    espera para acabar en el mismo error. Este es el caso que hacía que
  ///    buscar en avión tardase una eternidad.
  ///  - **Tiempo agotado**: sí, pero cuenta contra [_deadline]. Es el caso del
  ///    WiFi conectado pero sin salida: ahí no salta [SocketException], la
  ///    petición simplemente se queda colgada.
  ///
  /// Todo ello dentro de [_deadline], que envuelve el bucle entero: da igual
  /// en qué intento o en qué espera se ande, al agotarse se corta y se avisa.
  Future<http.Response> _get(Uri uri) {
    return _attemptAll(
      uri,
    ).timeout(_deadline, onTimeout: () => throw _unreachable);
  }

  /// El bucle de intentos, sin tope global: de eso se encarga [_get].
  Future<http.Response> _attemptAll(Uri uri) async {
    for (var attempt = 1; ; attempt++) {
      try {
        final response = await _client
            .get(uri, headers: const {'User-Agent': _userAgent})
            .timeout(_timeout);

        if (response.statusCode == 200) return response;
        if (response.statusCode < 500 || attempt == _attempts) {
          throw const FoodSearchException(
            'El buscador de alimentos no está disponible ahora mismo.',
          );
        }
      } on FoodSearchException {
        rethrow;
      } catch (e) {
        // Sin conexión no hay nada que reintentar: se falla ya y el buscador
        // combinado puede seguir con lo que tenga en local. Lo demás —tiempo
        // agotado y otros fallos de transporte— puede salir bien a la
        // siguiente, así que se reintenta.
        if (_isOffline(e) || attempt == _attempts) throw _unreachable;
      }

      // Solo se llega aquí si el intento falló y quedan más.
      await Future<void>.delayed(_retryBackoff * attempt);
    }
  }

  /// Sin red, DNS caído, tiempo agotado… para quien busca son el mismo
  /// problema, y ninguno se arregla con detalles técnicos.
  static const _unreachable = FoodSearchException(
    'No se ha podido conectar. Revisa tu conexión e inténtalo de nuevo.',
  );

  /// Si el fallo es «este dispositivo no tiene salida a internet», que es el
  /// único que no merece reintento.
  ///
  /// Se mira el mensaje y no el tipo a propósito. Lo suyo sería `on
  /// SocketException`, pero eso obliga a importar `dart:io` y con ello a
  /// perder la compilación a web. El cliente de `http` envuelve el
  /// `SocketException` del sistema en un `ClientException` conservando su
  /// mensaje tal cual, así que estas cadenas son las que de verdad llegan.
  ///
  /// Si alguna se escapa no pasa nada grave: el fallo cae en el camino de
  /// siempre y se reintenta, que es lo que se hacía antes de todo esto. El
  /// [_deadline] sigue acotando el peor caso.
  static bool _isOffline(Object error) {
    if (error is! http.ClientException) return false;
    final message = error.message.toLowerCase();
    return const [
      'failed host lookup', // DNS sin respuesta: el caso típico sin red.
      'no route to host',
      'network is unreachable',
      'connection refused',
      'connection failed',
    ].any(message.contains);
  }

  /// Convierte una ficha de producto en [Food], o devuelve null si no trae lo
  /// mínimo para ser útil: un nombre y unas calorías.
  static Food? _parseFood(Map<String, Object?> product) {
    final code = product['code'];
    if (code is! String || code.isEmpty) return null;

    // El nombre en español si lo tiene; si no, el genérico. Muchas fichas
    // solo traen uno de los dos.
    final name = _firstNonEmpty([
      product['product_name_es'],
      product['product_name'],
    ]);
    if (name == null) return null;

    final nutriments = product['nutriments'];
    if (nutriments is! Map<String, Object?>) return null;

    final calories = _energyPer100g(nutriments);
    // Sin calorías no hay nada que autorrellenar, que es justo para lo que se
    // busca el alimento.
    if (calories == null) return null;

    return Food(
      id: code,
      name: name,
      brand: _firstNonEmpty([product['brands']]),
      caloriesPer100g: calories,
      // Los macros sí se dan por cero cuando faltan: es habitual que una
      // ficha declare la energía y se deje alguno, y un cero de más en un
      // macro molesta menos que perder el alimento entero.
      proteinPer100g: _number(nutriments['proteins_100g']) ?? 0,
      carbsPer100g: _number(nutriments['carbohydrates_100g']) ?? 0,
      fatPer100g: _number(nutriments['fat_100g']) ?? 0,
      servingGrams: _servingGrams(product['serving_quantity']),
    );
  }

  /// Calorías por 100 g. Si la ficha no las da en kcal se convierten desde
  /// los kilojulios, que es la otra unidad en que las publica la API.
  static double? _energyPer100g(Map<String, Object?> nutriments) {
    final kcal = _number(nutriments['energy-kcal_100g']);
    if (kcal != null) return kcal;

    final kj =
        _number(nutriments['energy-kj_100g']) ??
        // `energy_100g` no dice su unidad en el nombre; la trae aparte.
        (nutriments['energy_unit'] == 'kJ'
            ? _number(nutriments['energy_100g'])
            : null);
    if (kj != null) return kj / _kjPerKcal;

    return null;
  }

  /// Factor oficial de conversión entre kilojulios y kilocalorías.
  static const _kjPerKcal = 4.184;

  /// La ración declarada, en gramos. Se descartan las absurdas: hay fichas con
  /// un 0 o con cantidades que no son de una ración, y proponerlas como
  /// cantidad de partida daría un cálculo sin sentido.
  static double? _servingGrams(Object? raw) {
    final grams = _number(raw);
    if (grams == null || grams <= 0 || grams > 2000) return null;
    return grams;
  }

  /// El primer valor que sea una cadena con algo dentro.
  static String? _firstNonEmpty(List<Object?> values) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  /// Los números de la API llegan unas veces como número y otras como cadena,
  /// según el campo y quién editara la ficha.
  static double? _number(Object? value) {
    if (value is num) {
      final result = value.toDouble();
      // La API usa NaN/infinito en fichas corruptas; no son cantidades.
      return result.isFinite ? result : null;
    }
    if (value is String) {
      final parsed = double.tryParse(value.replaceAll(',', '.'));
      return (parsed != null && parsed.isFinite) ? parsed : null;
    }
    return null;
  }
}
