import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';

/// Segmentado del diseño: píldoras dentro de una cápsula hundida. La opción
/// activa se rellena de oro. Sustituye al SegmentedButton de Material, que
/// traía su propio contorno y su marca de verificación.
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radius - 2),
        border: Border.all(color: palette.hairline),
      ),
      child: Row(
        children: [
          for (final value in values)
            Expanded(child: _pill(theme, palette, value)),
        ],
      ),
    );
  }

  Widget _pill(ThemeData theme, AppPalette palette, T value) {
    final isSelected = value == selected;

    return GestureDetector(
      onTap: () => onChanged(value),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Text(
          labelOf(value),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: isSelected ? AppColors.onAccent : palette.textSecondary,
          ),
        ),
      ),
    );
  }
}
