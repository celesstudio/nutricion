import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/diary_repository.dart';
import '../../domain/history_stats.dart';
import '../../domain/meal_entry.dart';

/// Estado del historial: entradas de un periodo y sus estadísticas.
class HistoryController extends ChangeNotifier {
  HistoryController({required DiaryRepository repository, DateTime? today})
    : _repository = repository,
      _fixedToday = today,
      _today = today ?? DateTime.now();

  final DiaryRepository _repository;

  /// El día que se le ha impuesto al controlador, si se le ha impuesto alguno.
  /// Con uno fijo no se pasa de día solo: lo ponen las pruebas, que quieren un
  /// hoy que no se mueva bajo los pies.
  final DateTime? _fixedToday;

  /// Hoy, tal y como lo ve el controlador. No es constante: al cruzar la
  /// medianoche avanza y el periodo se recarga, ver [_scheduleMidnight].
  DateTime _today;

  /// Salta en el primer instante del día siguiente. Es lo que hace que el
  /// gráfico estrene la barra de hoy a las 00:00 con la app abierta, en vez de
  /// esperar a que se apunte algo o a que se reabra la pantalla.
  Timer? _midnight;

  bool _disposed = false;

  /// Ventana del historial. Es fija: se enseñan siempre los últimos 56 días,
  /// sin selector, porque el periodo corto obligaba a cambiarlo cada vez para
  /// ver lo mismo. Ocho semanas justas, así la rejilla sale cuadrada.
  static const int rangeDays = 56;

  HistoryStats _stats = HistoryStats.empty;
  bool _loading = true;

  HistoryStats get stats => _stats;
  bool get loading => _loading;

  /// Hoy, a medianoche. Es el tope del periodo y el último día al que se
  /// puede apuntar algo: el historial corrige el pasado, no adivina el futuro.
  DateTime get today => DateTime(_today.year, _today.month, _today.day);

  /// El día más antiguo que cabe en el periodo. Fuera de él una entrada nueva
  /// se guardaría bien pero no se vería, que desconcierta.
  DateTime get firstDay => today.subtract(const Duration(days: rangeDays - 1));

  /// Si el día que se está enseñando ya no es el de hoy. Lo mira la pantalla
  /// al volver de segundo plano: ver [HistoryScreenState].
  bool get isStale {
    if (_fixedToday != null) return false;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day) != today;
  }

  Future<void> load() async {
    if (_disposed) return;
    // Cada recarga vuelve a preguntar qué día es: al despertar el aparato la
    // medianoche puede haber pasado sin que saltara el aviso.
    if (_fixedToday == null) _today = DateTime.now();
    _loading = true;
    notifyListeners();
    final entries = await _repository.entriesBetween(firstDay, today);
    final trackers = await _repository.trackersBetween(firstDay, today);
    // Se ha podido salir de la pantalla mientras la base de datos respondía, y
    // avisar a un oyente que ya no está lanza. Importa desde que recargar dejó
    // de ser siempre cosa de un gesto: el aviso de medianoche salta solo y no
    // hay nadie esperando el resultado.
    if (_disposed) return;
    _stats = HistoryStats.fromEntries(
      entries,
      today: today,
      trackers: trackers,
      from: firstDay,
    );
    _loading = false;
    _scheduleMidnight();
    notifyListeners();
  }

  /// Deja puesto el aviso de la próxima medianoche. Al saltar, hoy pasa a ser
  /// el día nuevo y se recarga: el periodo se corre un día, el gráfico estrena
  /// la barra en blanco y la de anteayer se cae por el otro extremo.
  ///
  /// Se rearma en cada [load] en vez de dejar uno periódico porque el reloj no
  /// avanza siempre parejo —suspender el aparato, cambiar de huso, el horario
  /// de verano—, y así cada vuelta se calcula contra la hora real.
  void _scheduleMidnight() {
    _midnight?.cancel();
    // Con un hoy impuesto no hay medianoche que esperar: el día no lo lleva el
    // reloj sino quien construyó el controlador.
    if (_fixedToday != null) return;

    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    // El segundo de más es para caer ya dentro del día nuevo: despertarse en el
    // filo deja a merced de que el reloj redondee hacia atrás y recargar el
    // mismo día otra vez.
    final wait = tomorrow.difference(now) + const Duration(seconds: 1);
    // Recargar ya se encarga de mirar el reloj y quedarse con el día nuevo.
    _midnight = Timer(wait, load);
  }

  @override
  void dispose() {
    _disposed = true;
    _midnight?.cancel();
    super.dispose();
  }

  /// Apunta un alimento en el día que traiga la entrada. Recarga después:
  /// cambian los totales del día, las medias del periodo y puede que la racha.
  Future<void> add(MealEntry entry) async {
    await _repository.add(entry);
    await load();
  }

  /// Borra un alimento de cualquier día del periodo.
  Future<void> remove(String id) async {
    await _repository.remove(id);
    await load();
  }
}
