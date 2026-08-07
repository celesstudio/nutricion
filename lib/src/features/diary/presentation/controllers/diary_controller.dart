import 'package:flutter/foundation.dart';

import '../../../profile/data/profile_repository.dart';
import '../../../profile/domain/profile.dart';
import '../../data/diary_repository.dart';
import '../../domain/daily_summary.dart';
import '../../domain/daily_tracker.dart';
import '../../domain/meal_entry.dart';

/// Estado del diario del día en curso.
class DiaryController extends ChangeNotifier {
  DiaryController({
    required DiaryRepository repository,
    ProfileRepository? profileRepository,
    DateTime Function()? now,
  }) : _repository = repository,
       _profileRepository = profileRepository,
       _now = now ?? DateTime.now,
       _day = (now ?? DateTime.now)();

  final DiaryRepository _repository;

  /// De dónde sale el objetivo de calorías. Opcional: sin él el diario se
  /// queda con el objetivo del perfil de partida, que es lo que hacía cuando
  /// la cifra estaba escrita a mano.
  final ProfileRepository? _profileRepository;

  /// Reloj de la app. Inyectable para fijar el día en los tests.
  final DateTime Function() _now;

  DateTime _day;

  /// Cuántos días atrás se está mirando. 0 es hoy, 1 el día anterior. Se
  /// guarda como desplazamiento y no como fecha fija para que, si la app se
  /// queda abierta pasada la medianoche, «hoy» siga siendo el día que toca.
  int _dayOffset = 0;

  List<MealEntry> _entries = const [];
  DailyTracker _tracker = const DailyTracker();
  bool _loading = true;
  String? _error;

  DateTime get day => _day;
  List<MealEntry> get entries => _entries;
  bool get loading => _loading;

  /// Si lo que se está viendo es el día de hoy. La pantalla lo usa para
  /// rotular la fecha y para no dejar avanzar más allá.
  bool get isToday => _dayOffset == 0;

  /// Cuántos días atrás se está mirando.
  int get dayOffset => _dayOffset;

  /// Por qué no se pudo cargar el diario, ya redactado, o null si cargó bien.
  String? get error => _error;

  /// Agua y ejercicio del día en curso.
  DailyTracker get tracker => _tracker;
  DailySummary get summary => DailySummary.fromEntries(_entries);

  Profile _profile = Profile.initial;

  /// Objetivo diario de calorías, deducido del perfil del usuario.
  int get calorieGoal => _profile.calorieGoal;

  /// Objetivo de cada macro, tal y como lo resuelva el perfil.
  MacroGoals get macroGoals => MacroGoals.fromProfile(_profile);

  double get progress =>
      calorieGoal == 0 ? 0 : (summary.calories / calorieGoal).clamp(0.0, 1.0);

  List<MealEntry> entriesOf(MealType type) =>
      _entries.where((e) => e.type == type).toList();

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      // El día se refresca en cada carga: si la app se queda abierta pasada
      // la medianoche, el diario pasa a mostrar el día nuevo. El
      // desplazamiento se aplica sobre ese hoy recién leído.
      _day = _now().subtract(Duration(days: _dayOffset));
      _entries = await _repository.entriesFor(_day);
      _tracker = await _repository.trackerFor(_day);
      // El perfil se relee en cada carga: así el objetivo se pone al día en
      // cuanto se vuelve del perfil tras haberlo cambiado.
      if (_profileRepository != null) {
        _profile = await _profileRepository.load();
      }
    } catch (e) {
      // Sin esto, un fallo al abrir la base dejaba el indicador girando para
      // siempre: la excepción se perdía en un future que nadie esperaba y la
      // app se quedaba en blanco sin decir por qué.
      _error = 'No se ha podido cargar el diario.';
      debugPrint('DiaryController.load falló: $e');
    }

    _loading = false;
    notifyListeners();
  }

  /// Cuántos días atrás se puede llegar a retroceder. Un tope generoso para
  /// corregir un despiste de días atrás, pero que evita que un dedo pegado a
  /// la flecha acabe consultando el año pasado.
  static const int maxDayOffset = 30;

  bool get canGoBack => _dayOffset < maxDayOffset;

  /// Retrocede un día. Es el caso de cenar tarde: pasada la medianoche el
  /// diario ya es el del día nuevo, y la cena hay que apuntarla en el
  /// anterior.
  Future<void> previousDay() => _goTo(_dayOffset + 1);

  /// Avanza un día. No pasa de hoy: el diario no admite apuntar el futuro.
  Future<void> nextDay() => _goTo(_dayOffset - 1);

  /// Vuelve al día de hoy de un salto.
  Future<void> goToToday() => _goTo(0);

  Future<void> _goTo(int offset) {
    final next = offset.clamp(0, maxDayOffset);
    if (next == _dayOffset) return Future.value();
    _dayOffset = next;
    return load();
  }

  Future<void> add(MealEntry entry) async {
    await _repository.add(entry);
    await load();
  }

  Future<void> remove(String id) async {
    await _repository.remove(id);
    await load();
  }

  /// Fija el agua del día en mililitros. El diálogo lleva su propia cuenta y
  /// devuelve el total, así que aquí se reemplaza en vez de sumar.
  Future<void> setWater(int millilitres) {
    final total = millilitres.clamp(0, _waterCeiling);
    return _saveTracker(_tracker.copyWith(waterMl: total));
  }

  /// Fija la valoración del ejercicio del día (1..5). Repetir la que ya está
  /// puesta la retira, que es como se deshace una valoración.
  Future<void> setExercise(int value) {
    final next = DailyTracker.clampStep(value);
    return _saveTracker(
      _tracker.copyWith(exercise: next == _tracker.exercise ? 0 : next),
    );
  }

  /// Tope de lo que se puede acumular en un día. No es un objetivo, solo un
  /// freno a que un dedo pegado al botón deje una cifra absurda guardada.
  static const int _waterCeiling = 10000;

  Future<void> _saveTracker(DailyTracker tracker) async {
    // El estado se actualiza antes de guardar: la fila de iconos responde al
    // toque sin esperar al disco, y el guardado no cambia lo que se pinta.
    _tracker = tracker;
    notifyListeners();
    await _repository.saveTracker(_day, tracker);
  }
}
