import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_modal.dart';
import '../../domain/daily_tracker.dart';

/// Diálogo del agua del día. Se suma por medidas de andar por casa (vaso,
/// media botella, litro) en lugar de teclear mililitros, y el total se ve
/// arriba para saber cuándo parar.
class WaterDialog extends StatefulWidget {
  const WaterDialog({super.key, required this.initialMl});

  final int initialMl;

  /// Abre el diálogo y devuelve los mililitros con los que se cierra, o null
  /// si no se ha tocado nada.
  static Future<int?> show(BuildContext context, {required int initialMl}) {
    return AppModal.show<int>(
      context,
      builder: (_) => WaterDialog(initialMl: initialMl),
    );
  }

  @override
  State<WaterDialog> createState() => _WaterDialogState();
}

class _WaterDialogState extends State<WaterDialog> {
  late int _millilitres = widget.initialMl;

  /// Tope de lo que se puede acumular en un día, el mismo que aplica el
  /// controlador al guardar.
  static const int _ceiling = 10000;

  void _add(int amount) {
    setState(() {
      _millilitres = (_millilitres + amount).clamp(0, _ceiling);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final tracker = DailyTracker(waterMl: _millilitres);

    return AppModal(
      title: 'Agua',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // El total manda: es lo que se viene a consultar y lo que confirma
          // que el toque ha entrado.
          Center(
            child: Text.rich(
              TextSpan(
                text: formatLitres(tracker.litres),
                children: [
                  TextSpan(
                    text: ' litros',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                ],
              ),
              // El estilo grande va en el widget, no solo en el span de la
              // cifra: así la línea se mide con la tipografía mayor y el
              // "litros" pequeño de al lado no queda recortado por abajo.
              style: theme.textTheme.headlineLarge,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var step = 1; step <= DailyTracker.steps; step++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Icon(
                      step <= tracker.waterSteps
                          ? Icons.local_drink
                          : Icons.local_drink_outlined,
                      size: 22,
                      color: step <= tracker.waterSteps
                          ? AppColors.water
                          : palette.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final serving in WaterServing.values) ...[
            _ServingButton(
              serving: serving,
              onPressed: () => _add(serving.millilitres),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              // Deshacer y vaciar son las dos salidas de un toque de más.
              Expanded(
                child: TextButton.icon(
                  onPressed: _millilitres == 0
                      ? null
                      : () => _add(-WaterServing.glass.millilitres),
                  icon: const Icon(Icons.remove, size: 18),
                  label: const Text('Quitar vaso'),
                ),
              ),
              Expanded(
                child: TextButton(
                  onPressed: _millilitres == 0
                      ? null
                      : () => setState(() => _millilitres = 0),
                  child: const Text('Vaciar'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_millilitres),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}

class _ServingButton extends StatelessWidget {
  const _ServingButton({required this.serving, required this.onPressed});

  final WaterServing serving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        alignment: Alignment.centerLeft,
      ),
      child: Row(
        children: [
          const Icon(Icons.add, size: 18, color: AppColors.water),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(serving.label, style: theme.textTheme.bodyMedium),
          ),
          Text(
            serving.amountLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              color: palette.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
