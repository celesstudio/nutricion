import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/daily_summary.dart';
import '../../domain/daily_tracker.dart';

/// Objetivo del día: calorías consumidas, restantes y macros.
/// Va suelto sobre el fondo, sin tarjeta que lo enmarque.
class GoalHeader extends StatelessWidget {
  const GoalHeader({
    super.key,
    required this.summary,
    required this.goal,
    required this.macroGoals,
    required this.progress,
    this.tracker = const DailyTracker(),
    this.onWaterPressed,
    this.onExercisePressed,
  });

  final DailySummary summary;
  final int goal;
  final MacroGoals macroGoals;
  final double progress;

  /// Agua y ejercicio del día, la columna que acompaña al anillo.
  final DailyTracker tracker;

  /// Qué hacer al tocar cada bloque de marcadores: la cabecera solo avisa,
  /// el registro se hace en el diálogo que abra quien la monte. Sin ellos los
  /// marcadores se pintan igual pero no responden.
  final VoidCallback? onWaterPressed;
  final VoidCallback? onExercisePressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final remaining = goal - summary.calories;
    final overGoal = remaining < 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // La fila no pasa del alto del anillo. Con el objetivo y los
        // marcadores repartiéndose el ancho, un rótulo que parta en dos
        // líneas (tipografía del sistema grande, pantalla estrecha) estiraría
        // la cabecera y dejaría sin sitio a la rejilla de comidas de abajo.
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 92),
          child: Row(
            children: [
              SizedBox(
                height: 92,
                width: 92,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        // Pasado el objetivo el anillo se completa y cambia de
                        // color: seguir girando leería como progreso.
                        value: progress.clamp(0.0, 1.0),
                        strokeWidth: 7,
                        strokeCap: StrokeCap.round,
                        color: overGoal ? AppColors.danger : AppColors.accent,
                        backgroundColor: palette.track,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // La cifra en el serif de marca: es el dato del día.
                        Text(
                          '${summary.calories}',
                          style: theme.textTheme.headlineMedium,
                        ),
                        Text(
                          'KCAL',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: palette.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                // Con el alto de la fila acotado, el bloque del objetivo se
                // escala en lugar de partir en dos líneas y desbordar.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Objetivo',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: palette.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text('$goal kcal', style: theme.textTheme.titleLarge),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        overGoal
                            ? 'Te has pasado ${-remaining} kcal'
                            : 'Te quedan $remaining kcal',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: overGoal
                              ? AppColors.danger
                              : palette.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              // Agua y ejercicio quedan a la derecha del objetivo: se leen de
              // un vistazo y se registran tocando el bloque.
              //
              // La columna se ciñe al alto del anillo: es la fila más alta de
              // la cabecera, y dejarla crecer con la tipografía del sistema
              // empujaba la rejilla de comidas fuera de pantalla en móviles
              // bajos. Dentro, cada marcador encoge su rótulo si hace falta.
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 92),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _TrackerRow(
                      icon: Icons.local_drink,
                      emptyIcon: Icons.local_drink_outlined,
                      label: '${formatLitres(tracker.litres)} litros',
                      semanticLabel: 'Agua bebida',
                      color: AppColors.water,
                      filled: tracker.waterSteps,
                      onPressed: onWaterPressed,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _TrackerRow(
                      icon: Icons.fitness_center,
                      emptyIcon: Icons.fitness_center_outlined,
                      label:
                          ExerciseLevel.fromValue(tracker.exercise)?.label ??
                          'Ejercicio',
                      semanticLabel: 'Ejercicio del día',
                      color: AppColors.exercise,
                      filled: tracker.exercise,
                      onPressed: onExercisePressed,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            _Macro(
              label: 'Proteínas',
              grams: summary.protein,
              target: macroGoals.protein,
              color: AppColors.protein,
            ),
            const SizedBox(width: AppSpacing.sm),
            _Macro(
              label: 'Carbohidratos',
              grams: summary.carbs,
              target: macroGoals.carbs,
              color: AppColors.carbs,
            ),
            const SizedBox(width: AppSpacing.sm),
            _Macro(
              label: 'Grasas',
              grams: summary.fat,
              target: macroGoals.fat,
              color: AppColors.fat,
            ),
          ],
        ),
      ],
    );
  }
}

/// Fila de cinco iconos que se llena de izquierda a derecha, como una barra
/// de progreso a pasos. Los cumplidos van en el color del marcador; los que
/// faltan, en gris y con el icono hueco, para que el avance se lea también
/// sin color.
///
/// El bloque entero es un botón: aquí solo se consulta, y registrar se hace
/// en el diálogo que abre. Tocar un icono suelto era rápido pero no dejaba
/// sumar un vaso ni valorar el día con palabras.
class _TrackerRow extends StatelessWidget {
  const _TrackerRow({
    required this.icon,
    required this.emptyIcon,
    required this.label,
    required this.semanticLabel,
    required this.color,
    required this.filled,
    this.onPressed,
  });

  final IconData icon;
  final IconData emptyIcon;
  final String label;
  final String semanticLabel;

  /// Color de los pasos cumplidos. Cada marcador lleva el suyo para que agua
  /// y ejercicio se distingan de un vistazo.
  final Color color;

  final int filled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Semantics(
      button: onPressed != null,
      label: '$semanticLabel: $filled de ${DailyTracker.steps}',
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: Padding(
          // Relleno justo: la columna de marcadores no puede crecer más que
          // el anillo de al lado, o empuja la rejilla de comidas fuera de la
          // pantalla en móviles bajos.
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: 2,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Los iconos ya no son tocables uno a uno: son la lectura del
              // marcador, y el toque lo recoge el bloque entero.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var step = 1; step <= DailyTracker.steps; step++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Icon(
                        step <= filled ? icon : emptyIcon,
                        size: 18,
                        color: step <= filled ? color : palette.textTertiary,
                      ),
                    ),
                ],
              ),
              // El rótulo cede antes que el bloque: con la tipografía del
              // sistema a tamaño grande se encoge en lugar de desbordar.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Macro extends StatelessWidget {
  const _Macro({
    required this.label,
    required this.grams,
    required this.target,
    required this.color,
  });

  final String label;
  final double grams;
  final double target;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final progress = target > 0 ? (grams / target).clamp(0.0, 1.0) : 0.0;
    final overTarget = target > 0 && grams > target;

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Barra de progreso del macro: se llena conforme se acerca al
          // objetivo y, igual que el anillo de calorías, se completa en rojo
          // al pasarse. La cifra se mantiene en la tinta principal.
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              color: overTarget ? AppColors.danger : color,
              backgroundColor: palette.track,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text.rich(
            TextSpan(
              text: grams.toStringAsFixed(0),
              style: theme.textTheme.titleLarge,
              children: [
                TextSpan(
                  text: ' g',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: palette.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
