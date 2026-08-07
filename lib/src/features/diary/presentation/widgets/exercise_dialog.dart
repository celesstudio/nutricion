import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_modal.dart';
import '../../domain/daily_tracker.dart';

/// Diálogo de la actividad física del día. No pide minutos ni ejercicios: es
/// una valoración personal del 1 al 5, con cada nivel nombrado para que la
/// escala signifique lo mismo un día y otro.
class ExerciseDialog extends StatefulWidget {
  const ExerciseDialog({super.key, required this.initial});

  final int initial;

  /// Devuelve la valoración con la que se cierra (0 si se retira), o null si
  /// no se ha tocado nada.
  static Future<int?> show(BuildContext context, {required int initial}) {
    return AppModal.show<int>(
      context,
      builder: (_) => ExerciseDialog(initial: initial),
    );
  }

  @override
  State<ExerciseDialog> createState() => _ExerciseDialogState();
}

class _ExerciseDialogState extends State<ExerciseDialog> {
  late int _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final selected = ExerciseLevel.fromValue(_value);

    return AppModal(
      title: 'Actividad física',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Las mancuernas hacen de escala: se tocan directamente y además
          // enseñan el nivel elegido, igual que se ve luego en la cabecera.
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final level in ExerciseLevel.values)
                  IconButton(
                    onPressed: () => setState(() {
                      // Tocar el nivel puesto lo retira: el día vuelve a
                      // quedar sin valorar.
                      _value = _value == level.value ? 0 : level.value;
                    }),
                    tooltip: level.label,
                    icon: Icon(
                      level.value <= _value
                          ? Icons.fitness_center
                          : Icons.fitness_center_outlined,
                      size: 26,
                      color: level.value <= _value
                          ? AppColors.exercise
                          : palette.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          // Altura fija: sin ella el diálogo pega un salto al pasar de "sin
          // valorar" a un nivel con descripción.
          SizedBox(
            height: 44,
            child: Center(
              child: selected == null
                  ? Text(
                      'Sin valorar',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: palette.textTertiary,
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          selected.label,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          selected.description,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: palette.textTertiary,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_value),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
