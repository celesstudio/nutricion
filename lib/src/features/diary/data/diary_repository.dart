import '../domain/daily_tracker.dart';
import '../domain/meal_entry.dart';

/// Origen de datos del diario. De momento en memoria; más adelante puede
/// respaldarse con almacenamiento local o remoto sin tocar la presentación.
abstract class DiaryRepository {
  Future<List<MealEntry>> entriesFor(DateTime day);

  /// Entradas entre dos días, ambos incluidos. Lo usa el historial para
  /// resumir varios días sin una consulta por día.
  Future<List<MealEntry>> entriesBetween(DateTime from, DateTime to);

  Future<void> add(MealEntry entry);

  Future<void> remove(String id);

  /// Marcadores de agua y ejercicio del día. Un día sin registrar devuelve
  /// el marcador a cero, no nulo: la pantalla siempre tiene algo que pintar.
  Future<DailyTracker> trackerFor(DateTime day);

  /// Marcadores entre dos días, ambos incluidos, indexados por clave de día.
  /// Solo trae los días con algo registrado: los que falten valen cero, y
  /// devolverlos vacíos sería llenar el mapa de ruido.
  Future<Map<String, DailyTracker>> trackersBetween(DateTime from, DateTime to);

  Future<void> saveTracker(DateTime day, DailyTracker tracker);
}

class InMemoryDiaryRepository implements DiaryRepository {
  InMemoryDiaryRepository({List<MealEntry>? seed}) : _entries = [...?seed];

  final List<MealEntry> _entries;
  final Map<String, DailyTracker> _trackers = {};

  @override
  Future<List<MealEntry>> entriesFor(DateTime day) async {
    return _entries.where((e) => _sameDay(e.date, day)).toList();
  }

  @override
  Future<List<MealEntry>> entriesBetween(DateTime from, DateTime to) async {
    final start = MealEntry.dayKey(from);
    final end = MealEntry.dayKey(to);
    final rows = _entries.where((e) {
      final key = MealEntry.dayKey(e.date);
      return key.compareTo(start) >= 0 && key.compareTo(end) <= 0;
    }).toList();
    rows.sort((a, b) => a.date.compareTo(b.date));
    return rows;
  }

  @override
  Future<void> add(MealEntry entry) async {
    _entries.add(entry);
  }

  @override
  Future<void> remove(String id) async {
    _entries.removeWhere((e) => e.id == id);
  }

  @override
  Future<DailyTracker> trackerFor(DateTime day) async {
    return _trackers[MealEntry.dayKey(day)] ?? const DailyTracker();
  }

  @override
  Future<Map<String, DailyTracker>> trackersBetween(
    DateTime from,
    DateTime to,
  ) async {
    final start = MealEntry.dayKey(from);
    final end = MealEntry.dayKey(to);
    return {
      for (final entry in _trackers.entries)
        if (entry.key.compareTo(start) >= 0 && entry.key.compareTo(end) <= 0)
          entry.key: entry.value,
    };
  }

  @override
  Future<void> saveTracker(DateTime day, DailyTracker tracker) async {
    _trackers[MealEntry.dayKey(day)] = tracker;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
