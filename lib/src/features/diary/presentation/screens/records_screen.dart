import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../foods/data/food_repository.dart';
import '../../domain/history_stats.dart';
import '../../domain/meal_entry.dart';
import '../widgets/add_entry_dialog.dart';

/// La lista de días registrados del periodo, con lo que se apuntó en cada uno.
///
/// Vive aparte del historial porque son dos tareas distintas: allí se mira
/// cómo va el periodo entero, y aquí se repasa y se corrige día a día. Sacarla
/// también deja que las tarjetas quepan varias de golpe, que es lo que hace
/// útil una lista que se recorre.
class RecordsScreen extends StatelessWidget {
  const RecordsScreen({
    super.key,
    required this.days,
    required this.onAdd,
    required this.onRemove,
    this.foodRepository,
  });

  /// Los días del periodo, del más reciente al más antiguo. Llegan ya
  /// calculados: esta pantalla no carga nada, la dueña de los datos sigue
  /// siendo la del historial.
  final List<DayRecord> days;

  /// Apunta un alimento en un día. Lo resuelve quien abre la pantalla, que es
  /// quien tiene el controlador.
  final Future<void> Function(DateTime day) onAdd;

  /// Borra una entrada. Recibe la entrada entera, no su id, para que quien la
  /// borra pueda ofrecer deshacerlo.
  final void Function(MealEntry entry) onRemove;

  /// Catálogo del que autorrellenar al apuntar. Ver [AddEntryDialog].
  final FoodRepository? foodRepository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Registros')),
      body: SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          itemCount: days.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            final record = days[index];
            return DayTile(
              record: record,
              onAdd: () => onAdd(record.day),
              onRemove: onRemove,
            );
          },
        ),
      ),
    );
  }
}

/// Un día del historial: cabecera con el total y, al abrirla, lo que se comió.
///
/// La cabecera se mantiene estrecha a propósito —tipografías de cuerpo y
/// relleno ajustado— para que entren cuatro días en una pantalla sin tener que
/// desplazar: la lista se lee de un vistazo, y el detalle solo aparece del día
/// que se abre.
class DayTile extends StatelessWidget {
  const DayTile({
    super.key,
    required this.record,
    required this.onAdd,
    required this.onRemove,
  });

  final DayRecord record;

  /// Apunta un alimento en este día.
  final VoidCallback onAdd;

  /// Borra uno de los de este día. Recibe la entrada entera, no su id, para
  /// que quien la borra pueda ofrecer deshacerlo.
  final void Function(MealEntry entry) onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final summary = record.summary;

    return Card(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        // Los tres ajustes que estrechan la cabecera: sin el alto mínimo que
        // ListTile reserva de serie, y con el relleno justo para que el texto
        // no toque el borde.
        dense: true,
        visualDensity: VisualDensity.compact,
        tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        minTileHeight: 0,
        title: Text(
          _formatDay(record.day),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          'P ${summary.protein.toStringAsFixed(0)} g · '
          'C ${summary.carbs.toStringAsFixed(0)} g · '
          'G ${summary.fat.toStringAsFixed(0)} g',
          style: theme.textTheme.labelSmall?.copyWith(
            color: palette.textTertiary,
          ),
        ),
        trailing: Text.rich(
          TextSpan(
            text: '${summary.calories}',
            style: theme.textTheme.titleMedium,
            children: [
              TextSpan(
                text: ' kcal',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: palette.textTertiary,
                ),
              ),
            ],
          ),
        ),
        childrenPadding: const EdgeInsets.only(bottom: AppSpacing.sm),
        children: [
          for (final entry in record.entries)
            // Se borra deslizando, igual que en el registro: el gesto ya está
            // aprendido y no hay que enseñar otro distinto para lo mismo.
            Dismissible(
              key: ValueKey(entry.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: AppSpacing.md),
                color: AppColors.danger.withValues(alpha: 0.18),
                child: const Icon(
                  Icons.delete_outline,
                  color: AppColors.danger,
                ),
              ),
              onDismissed: (_) => onRemove(entry),
              child: ListTile(
                dense: true,
                title: Text(entry.name, style: theme.textTheme.bodyMedium),
                subtitle: Text(
                  entry.type.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.textTertiary,
                  ),
                ),
                trailing: Text(
                  '${entry.calories} kcal',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          // Añadir al día que ya está abierto: el caso de "esto también lo
          // comí" no tiene que pasar por el calendario.
          ListTile(
            dense: true,
            onTap: onAdd,
            leading: Icon(Icons.add, color: theme.colorScheme.primary),
            title: Text(
              'Añadir a este día',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDay(DateTime day) {
    const months = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    const weekdays = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];
    return '${weekdays[day.weekday - 1]} '
        '${day.day} ${months[day.month - 1]}';
  }
}
