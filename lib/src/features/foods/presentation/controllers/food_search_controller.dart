import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/food_repository.dart';
import '../../domain/food.dart';

/// Estado del buscador de alimentos.
///
/// Escribir no dispara una búsqueda por tecla: [query] espera a que el usuario
/// haga una pausa ([_debounce]) antes de salir a la red. Y como aun así puede
/// haber varias peticiones en vuelo, las respuestas que llegan tarde se
/// descartan comparando [_requestId]: sin eso, una búsqueda vieja y lenta
/// podría pisar los resultados de la última.
class FoodSearchController extends ChangeNotifier {
  FoodSearchController({required FoodRepository repository})
    : _repository = repository;

  final FoodRepository _repository;

  static const _debounce = Duration(milliseconds: 350);

  /// Por debajo de dos letras cualquier búsqueda devuelve ruido, así que ni
  /// se lanza.
  static const _minLength = 2;

  Timer? _timer;

  /// La búsqueda en curso. Se cancela al empezar otra: sin esto, los
  /// resultados tardíos de la anterior seguirían llegando y pintándose.
  StreamSubscription<List<Food>>? _subscription;

  /// Número de la última búsqueda pedida. Solo la respuesta que lo lleve
  /// puede escribir en el estado.
  int _requestId = 0;

  String _query = '';
  List<Food> _results = const [];
  bool _loading = false;
  String? _error;

  String get query => _query;
  List<Food> get results => _results;
  bool get loading => _loading;

  /// Mensaje de fallo, ya redactado, o null si no lo hubo.
  String? get error => _error;

  /// Si la consulta es demasiado corta para buscar. La pantalla lo usa para
  /// invitar a escribir en lugar de decir que no hay resultados.
  bool get queryTooShort => _query.trim().length < _minLength;

  /// Si se ha buscado y no había nada.
  bool get isEmpty =>
      !_loading && _error == null && !queryTooShort && _results.isEmpty;

  /// Recoge lo que se va escribiendo. La búsqueda sale sola tras la pausa.
  void onQueryChanged(String value) {
    _query = value;
    _timer?.cancel();

    if (queryTooShort) {
      // Al vaciar la caja se limpia todo: dejar los resultados de antes bajo
      // una búsqueda que ya no existe induce a error.
      _subscription?.cancel();
      _subscription = null;
      // Invalida lo que siguiera en vuelo, para que no escriba encima.
      _requestId++;
      _results = const [];
      _error = null;
      _loading = false;
      notifyListeners();
      return;
    }

    // El indicador se enciende ya, durante la espera: quien escribe ve que su
    // búsqueda está en marcha y no que la app se ha quedado quieta.
    _loading = true;
    _error = null;
    notifyListeners();

    _timer = Timer(_debounce, () => _run(_query));
  }

  /// Repite la última búsqueda. Es lo que ofrece el botón de reintentar.
  Future<void> retry() => _run(_query);

  /// Lanza la búsqueda y va enseñando lo que llega.
  ///
  /// No espera a que todas las fuentes terminen: la tabla local responde al
  /// instante y sus platos se pintan ya, mientras la API sigue en camino. Esa
  /// es la diferencia entre ver resultados en cuanto se deja de escribir y
  /// mirar un indicador hasta que la API se rinde.
  Future<void> _run(String query) async {
    final id = ++_requestId;
    _subscription?.cancel();
    _loading = true;
    _error = null;
    // Los resultados de la búsqueda anterior se van: son de otra consulta y
    // dejarlos debajo del indicador induce a error.
    _results = const [];
    notifyListeners();

    final completer = Completer<void>();

    _subscription = _repository
        .searchStream(query)
        .listen(
          (results) {
            if (id != _requestId) return;
            _results = results;
            // En cuanto hay algo que enseñar se apaga el indicador a pantalla
            // completa: taparía justo lo que acaba de llegar. Que queden
            // fuentes por contestar se nota porque la lista crece.
            if (results.isNotEmpty) _loading = false;
            notifyListeners();
          },
          onError: (Object e) {
            if (id != _requestId) return;
            // Un error solo llega cuando ninguna fuente dio nada: el
            // repositorio combinado se lo calla si hay algo que enseñar.
            _results = const [];
            _error = e is FoodSearchException
                ? e.message
                : 'No se ha podido buscar. Inténtalo de nuevo.';
            _loading = false;
            notifyListeners();
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (id != _requestId) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            _loading = false;
            notifyListeners();
            if (!completer.isCompleted) completer.complete();
          },
          cancelOnError: true,
        );

    // Se devuelve una espera hasta el final de la búsqueda para que [retry] y
    // los tests puedan aguardar a que termine.
    return completer.future;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    // Invalida cualquier respuesta en vuelo: si llega después de esto, se
    // descarta en lugar de notificar sobre un controlador ya desechado.
    _requestId++;
    super.dispose();
  }
}
