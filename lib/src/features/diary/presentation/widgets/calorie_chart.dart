import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/history_stats.dart';
import 'macro_chart.dart';
import 'plot_area.dart';

/// Barras de calorías por día, de la más antigua a la más reciente.
class CalorieChart extends StatelessWidget {
  const CalorieChart({
    super.key,
    required this.days,
    required this.goal,
    this.expand = false,
  });

  /// Días en orden descendente, tal y como los devuelve [HistoryStats].
  final List<DayRecord> days;
  final int goal;

  /// Estira la zona de gráfico hasta llenar el alto que se le dé, en vez de
  /// quedarse en [minChartHeight]. Ver [PlotArea]: lo pide el historial, que
  /// reparte la pantalla entre las cuatro tarjetas para no desplazar.
  ///
  /// Solo vale dentro de un padre que acote el alto: en uno sin acotar —una
  /// lista, por ejemplo— no hay nada que llenar.
  final bool expand;

  /// Alto reservado bajo las barras para la inicial del día.
  static const double _labelBand = 18;

  /// Lo mínimo que puede medir la zona de gráfico y seguir leyéndose.
  ///
  /// Es deliberadamente corto: las cuatro tarjetas del historial —esta, los
  /// macros, el calendario y el botón de registros— tienen que caber juntas
  /// en una pantalla sin desplazar, y las dos de barras son las que más alto
  /// pueden ceder sin dejar de leerse.
  static const double minChartHeight = 96;

  /// Ancho máximo del hueco de cada día, márgenes incluidos. Con muchos días
  /// no llega a aplicarse (el reparto ya sale más estrecho); con pocos es lo
  /// que evita que la barra se estire hasta parecer una tarjeta.
  ///
  /// Es el mismo hueco que usa el gráfico de macros para el grupo del día:
  /// las dos tarjetas van una encima de otra y hablan de los mismos días, así
  /// que el día n de arriba tiene que caer sobre el día n de abajo. La barra
  /// de calorías ocupa el hueco entero —lo que allí ocupan las tres juntas—,
  /// que es lo que hace que las dos series se lean como una sola lectura.
  static const double _maxBarSlot = MacroChart.maxGroupSlot;

  /// Separación a cada lado de la barra dentro de su hueco. La misma que
  /// separa allí un grupo del siguiente, para que los huecos coincidan.
  static const double _barMargin = MacroChart.groupMargin;

  /// Lo que la escala sube por encima del objetivo cuando ningún día lo pasa.
  ///
  /// Es el aire sobre la línea de referencia: sin él quedaría pegada al techo
  /// del gráfico, que la hace parecer un tope y no una marca. Se dan 500 kcal
  /// porque es el orden de magnitud en el que se pasa uno de un día para otro,
  /// así que los excesos normales caben dentro sin mover la escala.
  static const int _headroom = 500;

  /// Huecos que se pintan siempre, haya datos o no. Con menos días la serie se
  /// completa por la izquierda con huecos vacíos: el gráfico mantiene su forma
  /// desde el primer día y los días que sí hay quedan a la derecha, que es
  /// donde estarán cuando se llene.
  static const int _minSlots = 10;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ordered = days.reversed.toList();
    // Los huecos que faltan para llegar al mínimo, delante de los días reales.
    final padding = _minSlots - ordered.length;
    // La escala llega de serie a [_headroom] por encima del objetivo, y sube
    // más solo si algún día lo pasa. Así la línea de referencia cae siempre en
    // el mismo sitio —a un margen fijo del techo, no pegada a él— y un día que
    // se pasa tiene sitio donde verse; con la escala justa en el objetivo,
    // cualquier exceso reajustaba el gráfico entero y el resto de días
    // encogían de un día para otro sin haber cambiado.
    final max = ordered.fold<int>(
      goal + _headroom,
      (top, d) => d.summary.calories > top ? d.summary.calories : top,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: 'Calorías por día'),
            const SizedBox(height: AppSpacing.md),
            PlotArea(
              expand: expand,
              height: minChartHeight,
              child: Stack(
                children: [
                  // Con pocos días, repartir el ancho a partes iguales daría
                  // barras enormes que se leen como bloques y no como una
                  // serie: se limita el grosor y el grupo se queda centrado.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Los huecos aún sin registrar: solo la pista de fondo,
                      // sin barra ni inicial, para que se lean como sitio por
                      // llenar y no como días a cero.
                      for (var i = 0; i < padding; i++)
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: _maxBarSlot,
                            ),
                            child: const _Bar(),
                          ),
                        ),
                      for (final record in ordered)
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: _maxBarSlot,
                            ),
                            // Dividir es seguro: la escala parte de [_headroom]
                            // por encima del objetivo, así que no llega a cero
                            // ni con el objetivo a cero.
                            child: _Bar(
                              record: record,
                              fraction: record.summary.calories / max,
                              overGoal: record.summary.calories > goal,
                            ),
                          ),
                        ),
                    ],
                  ),
                  // La línea del objetivo va la última del montón: cruza por
                  // delante de las barras. Detrás la tapaban justo los días
                  // que más importa mirar contra ella —los que la rebasan—,
                  // que son los que llegan a su altura y siguen. Transparente
                  // al dedo, eso sí: si no, se queda con los toques de esas
                  // mismas barras y dejan de enseñar sus kcal al pulsarlas.
                  //
                  // La etiqueta del día ocupa la banda de abajo (12 de texto
                  // más 6 de separación): la zona de barra es el resto, y es
                  // sobre ese resto sobre el que cae el objetivo. El alto se
                  // mide en vez de darse por sabido porque estirando no se
                  // conoce hasta que el padre reparte.
                  Positioned.fill(
                    bottom: _labelBand,
                    child: IgnorePointer(
                      child: Column(
                        children: [
                          // El hueco de arriba es lo que le falta al objetivo
                          // para llegar al techo de la escala; el trazo cae
                          // justo debajo. En el caso normal son las [_headroom]
                          // kcal de aire, y se encoge conforme algún día se
                          // pasa y estira la escala.
                          Flexible(
                            flex: ((1 - goal / max) * 1000).round(),
                            fit: FlexFit.tight,
                            child: const SizedBox.shrink(),
                          ),
                          _GoalLine(color: palette.goalLine),
                          Flexible(
                            flex: (goal / max * 1000).round(),
                            fit: FlexFit.tight,
                            child: const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // La leyenda va bajo las barras, en la misma fila y a la misma
            // altura que la de macros: las dos tarjetas se leen como una sola
            // y el rótulo cae donde ya se espera encontrarlo.
            const SizedBox(height: AppSpacing.sm),
            _GoalLegend(goal: goal),
          ],
        ),
      ),
    );
  }
}

/// Qué es la línea que cruza el gráfico y a cuántas kcal está.
///
/// Va bajo las barras y con el mismo tamaño de letra que la de macros, para
/// que las dos tarjetas midan lo mismo y los rótulos caigan a la misma altura.
class _GoalLegend extends StatelessWidget {
  const _GoalLegend({required this.goal});

  final int goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    // El Wrap se queda de red, igual que en los macros: con el texto del
    // sistema en grande el rótulo se sale, y antes que recortarlo pasa abajo.
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xs,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // La muestra repite el mismo trazo que cruza el gráfico —y en su
            // color—, no un rectángulo lleno: si no, la leyenda describe una
            // línea que no es la que se ve.
            SizedBox(
              width: 16,
              height: 1,
              child: _GoalLine(color: palette.goalLine),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              'Objetivo · $goal kcal',
              style: theme.textTheme.labelSmall?.copyWith(
                color: palette.textTertiary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Trazo discontinuo de la referencia del objetivo: un píxel de alto.
///
/// La misma pieza sirve para la que cruza el gráfico y para la muestra de la
/// leyenda, que así no puede describir una línea distinta de la que se ve.
class _GoalLine extends StatelessWidget {
  const _GoalLine({required this.color});

  final Color color;

  /// Largo del trazo y del hueco entre trazos.
  static const double _dash = 4;
  static const double _gap = 4;

  @override
  Widget build(BuildContext context) {
    // Ancho infinito para que se estire hasta donde la dejen: cruzando el
    // gráfico eso es de lado a lado, y en la leyenda es lo que mida la muestra
    // que la envuelve. Sin pedirlo se queda en cero y no se ve.
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _DashedLinePainter(color)),
    );
  }
}

/// Pinta los trazos de [_GoalLine] a lo ancho de lo que le den.
///
/// Se dibuja en vez de componerse con widgets porque el ancho no se conoce
/// hasta que el padre reparte: son dos tarjetas que estiran, y una fila de
/// trocitos tendría que medirse antes de saber cuántos caben.
class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    // Se pinta por el centro del alto que se le da, que es de un píxel: así el
    // trazo cae donde marca el objetivo y no medio píxel más arriba.
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += _GoalLine._dash + _GoalLine._gap) {
      // El último trazo se recorta en el borde en vez de asomar: la línea
      // acaba donde acaba el gráfico.
      final end = (x + _GoalLine._dash).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter old) => old.color != color;
}

class _Bar extends StatelessWidget {
  const _Bar({this.record, this.fraction = 0, this.overGoal = false});

  /// El día que pinta la barra, o `null` si es uno de los huecos por llenar:
  /// entonces se pinta la pista sola, sin parte llena ni inicial debajo.
  final DayRecord? record;
  final double fraction;
  final bool overGoal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final color = overGoal ? AppColors.danger : AppColors.accent;
    final record = this.record;

    final bar = Padding(
      padding: const EdgeInsets.symmetric(horizontal: CalorieChart._barMargin),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Expanded(
            child: Stack(
              children: [
                // Pista de fondo: la barra se lee como una parte del total
                // del día, no como un trazo suelto.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.track,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                if (record != null)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      alignment: Alignment.bottomCenter,
                      heightFactor: fraction.clamp(0.02, 1.0),
                      widthFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(3),
                        ),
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
                    // Interlineado ceñido a propósito: con el de serie la
                    // inicial pediría 15 px de caja y la banda —lo que se ha
                    // recortado para que las cuatro tarjetas quepan— se
                    // saldría.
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
    if (record == null) return bar;
    return Tooltip(message: '${record.summary.calories} kcal', child: bar);
  }

  static String _weekday(DateTime day) {
    const labels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    return labels[day.weekday - 1];
  }
}
