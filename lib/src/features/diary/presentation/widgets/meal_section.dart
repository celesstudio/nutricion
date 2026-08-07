import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/meal_entry.dart';

/// Caja de una comida del día con sus alimentos.
///
/// Está pensada para vivir dentro de una rejilla de altura fija: la caja no
/// crece con el contenido, es su lista interna la que se desplaza cuando hay
/// más alimentos de los que caben.
class MealSection extends StatelessWidget {
  const MealSection({
    super.key,
    required this.type,
    required this.entries,
    required this.onAdd,
    required this.onRemove,
  });

  final MealType type;
  final List<MealEntry> entries;
  final VoidCallback onAdd;
  final void Function(MealEntry entry) onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final total = entries.fold<int>(0, (sum, e) => sum + e.calories);

    return Card(
      child: InkWell(
        // Toda la caja añade: en una rejilla compacta el icono por sí solo
        // sería un objetivo de toque pequeño.
        onTap: onAdd,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      type.label.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: palette.textTertiary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(Icons.add, size: 16, color: theme.colorScheme.primary),
                ],
              ),
              const SizedBox(height: 2),
              // El total en el serif de marca: es la cifra de la caja.
              Text.rich(
                TextSpan(
                  text: '$total',
                  style: theme.textTheme.headlineSmall,
                  children: [
                    TextSpan(
                      text: ' kcal',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: entries.isEmpty
                    ? Align(
                        alignment: Alignment.topLeft,
                        child: Text(
                          'Sin alimentos',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: palette.textTertiary,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.zero,
                        itemCount: entries.length,
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return _EntryRow(
                            entry: entry,
                            onRemove: () => onRemove(entry),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry, required this.onRemove});

  final MealEntry entry;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: const Icon(
          Icons.delete_outline,
          size: 16,
          color: AppColors.danger,
        ),
      ),
      onDismissed: (_) => onRemove(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                entry.name,
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              '${entry.calories}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: palette.textTertiary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
