import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/history_stats.dart';
import 'plot_area.dart';

/// Los tres macros por día, en barras agrupadas: proteínas, carbohidratos y
/// grasas, siempre en ese orden.
///
/// A diferencia de las calorías, aquí no hay una línea de objetivo: lo que se
/// mira es el reparto entre los tres y cómo cambia de un día a otro, así que
/// las tres barras comparten escala —los gramos son gramos— y se comparan
/// entre sí tanto dentro del día como a lo largo del periodo.
class MacroChart extends StatelessWidget {
  const MacroChart({super.key, required this.days, this.expand = false});

  /// Días en orden descendente, tal y como los devuelve [HistoryStats].
  final List<DayRecord> days;

  /// Estira la zona de barras hasta llenar el alto que se le dé, en vez de
  /// quedarse en [minChartHeight]. Lo pide el historial, que le da a la
  /// tarjeta el alto sobrante de la pantalla para no tener que desplazar.
  ///
  /// Solo vale dentro de un padre que acote el alto: en uno sin acotar —una
  /// lista, por ejemplo— no hay nada que llenar.
  final bool expand;

  /// Alto reservado bajo las barras para la inicial del día.
  static const double _labelBand = 18;

  /// Lo mínimo que puede medir la zona de gráfico, banda de la etiqueta
  /// incluida, y seguir leyéndose.
  ///
  /// Corto a propósito, por lo mismo que el de las calorías: las cuatro
  /// tarjetas del historial tienen que caber juntas en una pantalla. Se mide
  /// igual que allí —banda incluida— para que el historial pueda sumar los
  /// dos mínimos sin saber cómo se reparte cada uno por dentro.
  static const double minChartHeight = 78 + _labelBand;

  /// Ancho máximo del grupo de un día, márgenes incluidos. Con pocos días
  /// evita que las tres barras se estiren hasta parecer bloques.
  ///
  /// Lo comparte el gráfico de calorías, que va justo encima: reparte el ancho
  /// en huecos de esta misma medida para que el día n de arriba caiga sobre el
  /// día n de aquí. Cambiarlo mueve las dos tarjetas a la vez, que es lo que
  /// se pretende.
  static const double maxGroupSlot = 34;

  /// Separación a cada lado del grupo. La lee también el gráfico de calorías,
  /// que va encima y reparte el ancho en los mismos huecos: ver [maxGroupSlot].
  static const double groupMargin = 2;

  /// Separación a cada lado de cada barra dentro del grupo.
  static const double _barMargin = 0.5;

  /// Grupos que se pintan siempre, haya datos o no. Igual que en las calorías:
  /// con menos días la serie se completa por la izquierda con grupos vacíos,
  /// así el gráfico tiene su forma desde el primer día.
  static const int _minSlots = 10;

  /// Los tres macros, en el orden en que se pintan. Es el mismo del resumen
  /// del día, y cada uno con su color: el mismo que lleva su barra en la
  /// primera pantalla, para que no haya que reaprender cuál es cuál al
  /// cambiar de pantalla.
  ///
  /// Los nombres van abreviados: enteros no caben los tres en una fila de un
  /// móvil y la leyenda se partía en dos líneas, que es alto que esta tarjeta
  /// no tiene —es una de las cuatro que han de caber juntas en el historial—.
  /// Aquí se puede acortar sin perder nada porque el color ya lleva el peso
  /// de decir cuál es cuál: la leyenda solo lo confirma, y son los mismos
  /// tonos que el resumen del día, donde sí van con el nombre entero.
  static const List<_MacroSpec> _macros = [
    _MacroSpec('Prot.', AppColors.protein),
    _MacroSpec('Carbs.', AppColors.carbs),
    _MacroSpec('Grasas', AppColors.fat),
  ];

  @override
  Widget build(BuildContext context) {
    final ordered = days.reversed.toList();
    // Escala común a los tres: el macro más alto de todo el periodo. Con una
    // escala por macro las barras se verían parecidas aunque las cantidades
    // no lo fueran, que es justo lo contrario de lo que se viene a ver.
    var max = 0.0;
    for (final record in ordered) {
      for (final value in _valuesOf(record)) {
        if (value > max) max = value;
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            const SectionHeader(title: 'Macros por día'),
            const SizedBox(height: AppSpacing.md),
            PlotArea(
              expand: expand,
              height: minChartHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Los grupos aún sin registrar: las tres pistas de fondo,
                  // sin parte llena ni inicial, para que se lean como sitio
                  // por llenar y no como días a cero.
                  for (var i = 0; i < _minSlots - ordered.length; i++)
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: maxGroupSlot,
                        ),
                        child: const _DayGroup(max: 0),
                      ),
                    ),
                  for (final record in ordered)
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: maxGroupSlot,
                        ),
                        child: _DayGroup(record: record, max: max),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // El color distingue las barras, pero no dice cuál es cuál: eso
            // lo pone la leyenda.
            const _Legend(),
          ],
        ),
      ),
    );
  }

  static List<double> _valuesOf(DayRecord record) => [
    record.summary.protein,
    record.summary.carbs,
    record.summary.fat,
  ];
}

/// Un macro: cómo se llama y de qué color se pinta.
class _MacroSpec {
  const _MacroSpec(this.label, this.color);

  final String label;
  final Color color;
}

/// Las tres barras de un día, pegadas entre sí y separadas del día siguiente.
class _DayGroup extends StatelessWidget {
  const _DayGroup({this.record, required this.max});

  /// El día que pinta el grupo, o `null` si es uno de los huecos por llenar:
  /// entonces se pintan las pistas solas, sin parte llena ni inicial debajo.
  final DayRecord? record;
  final double max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final record = this.record;
    final values = record == null
        ? const [0.0, 0.0, 0.0]
        : MacroChart._valuesOf(record);

    final group = Padding(
      padding: const EdgeInsets.symmetric(horizontal: MacroChart.groupMargin),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < MacroChart._macros.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: MacroChart._barMargin,
                      ),
                      child: _Bar(
                        color: MacroChart._macros[i].color,
                        track: palette.track,
                        fraction: max == 0 ? 0 : values[i] / max,
                        filled: record != null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 12,
            child: record == null
                ? null
                : Text(
                    _weekday(record.day),
                    // Interlineado ceñido, igual que en las calorías: la caja
                    // de serie no cabría en la banda recortada.
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.textTertiary,
                      height: 1,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                  ),
          ),
        ],
      ),
    );

    // Sin día que contar no hay nada que decir al mantener pulsado.
    if (record == null) return group;
    return Tooltip(
      message:
          '${_dayLabel(record.day)}\n'
          'P ${values[0].toStringAsFixed(0)} g · '
          'C ${values[1].toStringAsFixed(0)} g · '
          'G ${values[2].toStringAsFixed(0)} g',
      child: group,
    );
  }

  static String _weekday(DateTime day) {
    const labels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    return labels[day.weekday - 1];
  }

  static String _dayLabel(DateTime day) {
    final d = day.day.toString().padLeft(2, '0');
    final m = day.month.toString().padLeft(2, '0');
    return '$d/$m';
  }
}

/// Una barra: la pista de fondo con la parte llena encima.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.color,
    required this.track,
    required this.fraction,
    this.filled = true,
  });

  final Color color;
  final Color track;
  final double fraction;

  /// Si el día tiene registro. Sin él se pinta solo la pista: un hueco por
  /// llenar no es un día a cero.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: track,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        if (filled)
          Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              alignment: Alignment.bottomCenter,
              // Un día sin ese macro deja un resto visible en lugar de nada:
              // así se ve que el día existe y que el valor es cero, que no es
              // lo mismo que un hueco en la serie.
              heightFactor: fraction.clamp(0.02, 1.0),
              widthFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Qué tono es cada macro.
///
/// Se pinta igual que la del gráfico de calorías —misma fila bajo las barras,
/// misma muestra y mismo tamaño de letra— para que las dos tarjetas, que van
/// una encima de otra, midan lo mismo y se lean como una sola.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final style = theme.textTheme.labelSmall?.copyWith(
      color: palette.textTertiary,
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    );

    // Abreviados caben los tres en una fila, que es como se pretende que se
    // vean. El Wrap se queda de red: con el texto del sistema en grande hasta
    // los rótulos cortos se salen, y antes que recortarlos pasan abajo.
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xs,
      children: [
        for (final macro in MacroChart._macros)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: macro.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(macro.label, style: style),
            ],
          ),
      ],
    );
  }
}
