import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';

/// Fecha del diario que se está viendo, con flechas para movese al día
/// anterior y volver.
///
/// Existe por las cenas tardías: pasada la medianoche el registro ya es el del
/// día nuevo, y lo que se acaba de cenar pertenece al anterior. Sin esto había
/// que irse al historial a corregirlo.
class DaySelector extends StatelessWidget {
  const DaySelector({
    super.key,
    required this.day,
    required this.dayOffset,
    this.canGoBack = true,
    this.onPrevious,
    this.onNext,
    this.onToday,
  });

  final DateTime day;

  /// Cuántos días atrás está [day] respecto a hoy. 0 es hoy.
  final int dayOffset;

  /// Si queda margen para seguir retrocediendo.
  final bool canGoBack;

  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// Volver a hoy de un salto. Solo se ofrece cuando no se está ya en hoy.
  final VoidCallback? onToday;

  bool get _isToday => dayOffset == 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Row(
      children: [
        IconButton(
          onPressed: canGoBack ? onPrevious : null,
          icon: const Icon(Icons.chevron_left),
          tooltip: 'Día anterior',
        ),
        Expanded(
          child: Semantics(
            button: !_isToday,
            child: InkWell(
              // Tocar el rótulo vuelve a hoy: es el atajo para deshacer el
              // paseo por días atrás sin ir pulsando la flecha derecha.
              onTap: _isToday ? null : onToday,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _label(day, dayOffset),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    if (!_isToday)
                      Text(
                        'Toca para volver a hoy',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: palette.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        IconButton(
          // Hoy es el tope: el diario no admite apuntar el futuro.
          onPressed: _isToday ? null : onNext,
          icon: const Icon(Icons.chevron_right),
          tooltip: 'Día siguiente',
        ),
      ],
    );
  }

  /// Rótulo de la fecha. Los dos días recientes van con nombre propio, que es
  /// como se piensa en ellos; del tercero en adelante, con la fecha.
  static String _label(DateTime day, int dayOffset) {
    return switch (dayOffset) {
      0 => 'Hoy',
      1 => 'Ayer',
      _ => formatDay(day),
    };
  }

  @visibleForTesting
  static String formatDay(DateTime day) {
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
    return '${weekdays[day.weekday - 1]} ${day.day} ${months[day.month - 1]}';
  }
}
