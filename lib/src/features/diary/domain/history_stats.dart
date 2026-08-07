import 'daily_summary.dart';
import 'daily_tracker.dart';
import 'meal_entry.dart';

/// Un día del calendario de marcadores, con lo que se bebió y se movió uno.
/// A diferencia de [DayRecord], existe aunque el día esté vacío: el calendario
/// pinta el periodo entero, y un hueco sin registro también dice algo.
class TrackerDay {
  const TrackerDay({required this.day, required this.tracker});

  final DateTime day;
  final DailyTracker tracker;
}

/// Un día del historial con sus totales y las entradas que lo componen.
class DayRecord {
  const DayRecord({
    required this.day,
    required this.summary,
    required this.entries,
  });

  final DateTime day;
  final DailySummary summary;
  final List<MealEntry> entries;
}

/// Resumen de un periodo del historial: medias, extremos y días registrados.
class HistoryStats {
  const HistoryStats({
    required this.days,
    required this.trackedDays,
    required this.averageCalories,
    required this.averageProtein,
    required this.averageCarbs,
    required this.averageFat,
    required this.bestDay,
    required this.currentStreak,
    this.trackerDays = const [],
  });

  /// Construye el historial de los días registrados en [entries], ordenados
  /// del más reciente al más antiguo.
  ///
  /// [trackers] son los marcadores de agua y ejercicio del periodo, indexados
  /// por clave de día; con [from] marcan el calendario, que abarca de ese día
  /// a [today] aunque no haya nada apuntado en medio.
  factory HistoryStats.fromEntries(
    Iterable<MealEntry> entries, {
    required DateTime today,
    Map<String, DailyTracker> trackers = const {},
    DateTime? from,
  }) {
    final byDay = <String, List<MealEntry>>{};
    for (final entry in entries) {
      byDay.putIfAbsent(MealEntry.dayKey(entry.date), () => []).add(entry);
    }

    // Hoy está en la serie desde que empieza el día, aunque aún no se haya
    // apuntado nada: el gráfico enseña el día en curso a cero y se va llenando
    // conforme se come, en vez de aparecer de golpe con el primer registro.
    byDay.putIfAbsent(MealEntry.dayKey(today), () => const []);

    final days =
        byDay.entries
            .map(
              (e) => DayRecord(
                day: DateTime.parse(e.key),
                summary: DailySummary.fromEntries(e.value),
                entries: e.value,
              ),
            )
            .toList()
          ..sort((a, b) => b.day.compareTo(a.day));

    // El calendario se arma aparte de las comidas: se puede haber bebido agua
    // o salido a correr un día en el que no se apuntó nada de comer.
    final trackerDays = _calendar(trackers, from: from, to: today);

    // Hoy en blanco se pinta, pero no cuenta: las medias, la racha y el día
    // récord se calculan sobre lo que de verdad se ha apuntado. Si contara,
    // empezar el día bajaría la media del periodo por el mero hecho de que ha
    // amanecido, que no es lo que dice el número.
    final recorded = days.where((d) => d.entries.isNotEmpty).toList();

    // Sin nada apuntado no hay medias ni récord que dar, pero sí una serie que
    // pintar: la de hoy en blanco. Por eso se pasan los [days] igualmente en
    // vez de devolver [empty], que es el estado de antes de saber siquiera qué
    // día es.
    if (recorded.isEmpty) {
      return HistoryStats(
        days: days,
        trackedDays: 0,
        averageCalories: 0,
        averageProtein: 0,
        averageCarbs: 0,
        averageFat: 0,
        bestDay: null,
        currentStreak: 0,
        trackerDays: trackerDays,
      );
    }

    var calories = 0;
    var protein = 0.0;
    var carbs = 0.0;
    var fat = 0.0;
    var best = recorded.first;
    for (final record in recorded) {
      calories += record.summary.calories;
      protein += record.summary.protein;
      carbs += record.summary.carbs;
      fat += record.summary.fat;
      if (record.summary.calories > best.summary.calories) best = record;
    }
    final count = recorded.length;

    return HistoryStats(
      days: days,
      trackedDays: count,
      averageCalories: calories / count,
      averageProtein: protein / count,
      averageCarbs: carbs / count,
      averageFat: fat / count,
      bestDay: best,
      currentStreak: _streak(
        recorded.map((d) => MealEntry.dayKey(d.day)).toSet(),
        today,
      ),
      trackerDays: trackerDays,
    );
  }

  static const empty = HistoryStats(
    days: [],
    trackedDays: 0,
    averageCalories: 0,
    averageProtein: 0,
    averageCarbs: 0,
    averageFat: 0,
    bestDay: null,
    currentStreak: 0,
  );

  final List<DayRecord> days;
  final int trackedDays;
  final double averageCalories;
  final double averageProtein;
  final double averageCarbs;
  final double averageFat;

  /// Día con más calorías registradas, o `null` si no hay ninguno.
  final DayRecord? bestDay;

  /// Días consecutivos con registro terminando hoy (o ayer, si hoy aún
  /// no se ha registrado nada: la racha no se rompe hasta pasar el día).
  final int currentStreak;

  /// El periodo entero, día a día y del más antiguo al más reciente, con sus
  /// marcadores de agua y ejercicio. Va en orden de lectura porque se pinta
  /// como calendario, no como lista de registros.
  final List<TrackerDay> trackerDays;

  /// Si no hay nada que contar del periodo. Mira los días registrados y no
  /// [days], que desde que amanece trae el día en curso aunque esté en blanco:
  /// ese día solo, sin nada apuntado, sigue siendo un historial vacío.
  bool get isEmpty => trackedDays == 0;

  /// Los días con algo apuntado, del más reciente al más antiguo. Es lo que se
  /// repasa y se corrige; [days] además trae el de hoy aunque esté vacío,
  /// porque los gráficos sí lo pintan.
  List<DayRecord> get recordedDays =>
      days.where((d) => d.entries.isNotEmpty).toList();

  /// Si hay algo que enseñar en el calendario: un periodo sin una sola gota
  /// de agua ni un día de ejercicio no merece dos cajas vacías.
  bool get hasTrackerData =>
      trackerDays.any((d) => d.tracker.waterMl > 0 || d.tracker.exercise > 0);

  /// Los días de [from] a [to], con su marcador o uno a cero si no lo tienen.
  /// Sin [from] no hay periodo que dibujar y el calendario se queda vacío.
  static List<TrackerDay> _calendar(
    Map<String, DailyTracker> trackers, {
    required DateTime? from,
    required DateTime to,
  }) {
    if (from == null) return const [];
    final start = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day);
    final days = <TrackerDay>[];
    for (
      var cursor = start;
      !cursor.isAfter(end);
      cursor = cursor.add(const Duration(days: 1))
    ) {
      days.add(
        TrackerDay(
          day: cursor,
          tracker: trackers[MealEntry.dayKey(cursor)] ?? const DailyTracker(),
        ),
      );
    }
    return days;
  }

  /// Racha de claves de día consecutivas hacia atrás desde hoy.
  static int _streak(Set<String> keys, DateTime today) {
    final start = DateTime(today.year, today.month, today.day);
    if (!keys.contains(MealEntry.dayKey(start)) &&
        !keys.contains(
          MealEntry.dayKey(start.subtract(const Duration(days: 1))),
        )) {
      return 0;
    }
    var cursor = keys.contains(MealEntry.dayKey(start))
        ? start
        : start.subtract(const Duration(days: 1));
    var streak = 0;
    while (keys.contains(MealEntry.dayKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}
