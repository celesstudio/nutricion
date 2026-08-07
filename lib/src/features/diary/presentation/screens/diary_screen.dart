import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../foods/data/food_repository.dart';
import '../../../profile/data/profile_repository.dart';
import '../../data/diary_repository.dart';
import '../../domain/meal_entry.dart';
import '../controllers/diary_controller.dart';
import '../widgets/add_entry_dialog.dart';
import '../widgets/day_selector.dart';
import '../widgets/exercise_dialog.dart';
import '../widgets/goal_header.dart';
import '../widgets/meal_section.dart';
import '../widgets/water_dialog.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({
    super.key,
    required this.repository,
    this.profileRepository,
    this.foodRepository,
    this.onChanged,
  });

  final DiaryRepository repository;

  /// De dónde sale el objetivo de calorías. Ver [DiaryController].
  final ProfileRepository? profileRepository;

  /// Catálogo del que autorrellenar calorías y macros al dar de alta un
  /// alimento. Opcional: sin él el diálogo de alta solo se rellena a mano.
  final FoodRepository? foodRepository;

  /// Aviso de que el diario ha cambiado, para que el historial se recargue.
  final VoidCallback? onChanged;

  @override
  State<DiaryScreen> createState() => DiaryScreenState();
}

class DiaryScreenState extends State<DiaryScreen> {
  late final DiaryController _controller = DiaryController(
    repository: widget.repository,
    profileRepository: widget.profileRepository,
  )..load();

  /// Objetivo de calorías vigente. Lo usa el contenedor para que el historial
  /// dibuje su línea de objetivo con la misma cifra que el registro.
  int get calorieGoal => _controller.calorieGoal;

  /// Recarga el diario. La usa el contenedor al volver del perfil, donde se
  /// ha podido cambiar el objetivo.
  Future<void> refresh() => _controller.load();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addEntry(MealType type) async {
    final entry = await AddEntryDialog.show(
      context,
      type: type,
      day: _controller.day,
      foodRepository: widget.foodRepository,
    );
    if (entry != null) {
      await _controller.add(entry);
      widget.onChanged?.call();
    }
  }

  Future<void> _editWater() async {
    final millilitres = await WaterDialog.show(
      context,
      initialMl: _controller.tracker.waterMl,
    );
    if (millilitres == null) return;
    // El diálogo ya trae el total al que se quiere llegar, así que se fija en
    // vez de sumar: si no, cerrar dos veces contaría el agua por duplicado.
    await _controller.setWater(millilitres);
  }

  Future<void> _editExercise() async {
    final value = await ExerciseDialog.show(
      context,
      initial: _controller.tracker.exercise,
    );
    if (value == null) return;
    await _controller.setExercise(value);
  }

  Future<void> _removeEntry(String id) async {
    await _controller.remove(id);
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.error case final error?) {
          return _LoadFailure(message: error, onRetry: _controller.load);
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            children: [
              // La fecha va lo primero: al abrir la app en la madrugada tiene
              // que verse de un vistazo que el diario ya es el del día nuevo,
              // y desde ahí se retrocede a la cena de anoche.
              DaySelector(
                day: _controller.day,
                dayOffset: _controller.dayOffset,
                canGoBack: _controller.canGoBack,
                onPrevious: _controller.previousDay,
                onNext: _controller.nextDay,
                onToday: _controller.goToToday,
              ),
              const SizedBox(height: AppSpacing.sm),
              GoalHeader(
                summary: _controller.summary,
                goal: _controller.calorieGoal,
                macroGoals: _controller.macroGoals,
                progress: _controller.progress,
                tracker: _controller.tracker,
                onWaterPressed: _editWater,
                onExercisePressed: _editExercise,
              ),
              const SizedBox(height: AppSpacing.lg),
              // La rejilla ocupa lo que quede de alto: la pantalla nunca se
              // desplaza, son las cajas las que lo hacen por dentro si una
              // comida acumula muchos alimentos.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // La proporción se deriva del hueco real para que las dos
                    // filas encajen justas, sin recortes ni desbordamiento en
                    // pantallas bajas.
                    const spacing = 12.0;
                    final width = (constraints.maxWidth - spacing) / 2;
                    final height = (constraints.maxHeight - spacing) / 2;
                    return GridView.count(
                      crossAxisCount: 2,
                      childAspectRatio: width / height,
                      mainAxisSpacing: spacing,
                      crossAxisSpacing: spacing,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      children: [
                        for (final type in MealType.values)
                          MealSection(
                            type: type,
                            entries: _controller.entriesOf(type),
                            onAdd: () => _addEntry(type),
                            onRemove: (entry) => _removeEntry(entry.id),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Aviso de que el diario no ha podido cargar, con la opción de reintentar.
///
/// Antes, un fallo al abrir la base dejaba el indicador girando sin fin: la
/// app parecía colgada y no había forma de saber qué pasaba ni de volver a
/// intentarlo sin cerrarla.
class _LoadFailure extends StatelessWidget {
  const _LoadFailure({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 40, color: theme.colorScheme.error),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => onRetry(),
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
