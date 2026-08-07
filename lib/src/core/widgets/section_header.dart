import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// Rótulo en versalitas que encabeza las secciones ("HOY", "REGISTROS"...),
/// con una acción opcional a la derecha.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = Text(
      title.toUpperCase(),
      style: theme.textTheme.labelSmall?.copyWith(
        color: context.palette.textTertiary,
      ),
      // Un rótulo de sección nunca merece una segunda línea: si le falta
      // ancho —porque comparte fila, o porque el texto del sistema va en
      // grande— se recorta, que es lo que menos mueve lo que va debajo.
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    if (actionLabel == null) return label;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        label,
        GestureDetector(
          onTap: onAction,
          child: Text(
            actionLabel!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
