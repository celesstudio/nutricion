import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/daily_tracker.dart';
import '../../domain/history_stats.dart';

/// Las dos rejillas de seguimiento —agua a la izquierda, actividad a la
/// derecha— en una sola caja.
///
/// Van juntas porque se leen juntas: sobre el mismo periodo y una al lado de
/// la otra, un vistazo basta para ver si los días de beber poco son los mismos
/// en los que tampoco se movió uno.
class TrackerCalendar extends StatelessWidget {
  const TrackerCalendar({super.key, required this.days});

  /// El periodo entero, del día más antiguo al más reciente.
  final List<TrackerDay> days;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          // A la misma altura arriba: las dos cabeceras y las dos primeras
          // filas de casillas se leen en línea, que es lo que permite
          // comparar. Cada mitad crece hasta donde le pida su leyenda.
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _TrackerGrid.water(days: days)),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _TrackerGrid.exercise(days: days)),
          ],
        ),
      ),
    );
  }
}

/// Calendario de intensidad al estilo del de GitHub: una casilla por día,
/// tanto más teñida cuanto más se registró.
///
/// El agua y el ejercicio se miden en unidades que no se parecen en nada
/// (mililitros contra una valoración del 1 al 5), así que cada rejilla trae su
/// propia forma de convertir el día en un nivel del 0 al [_levels]; lo que
/// comparten es la rejilla, que es lo que hace que se lean de un vistazo.
class _TrackerGrid extends StatelessWidget {
  const _TrackerGrid({
    required this.title,
    required this.days,
    required this.color,
    required this.levelOf,
    required this.labelOf,
    required this.legendLow,
    required this.legendHigh,
  });

  /// Calendario del agua bebida, media botella por nivel.
  factory _TrackerGrid.water({required List<TrackerDay> days}) {
    return _TrackerGrid(
      title: 'Agua',
      days: days,
      color: AppColors.water,
      // La misma escala que las botellas del diario: medio litro por nivel,
      // de modo que un día lleno aquí es un día lleno allí.
      levelOf: (tracker) => tracker.waterSteps,
      labelOf: (tracker) => tracker.waterMl == 0
          ? 'Sin agua registrada'
          : '${formatLitres(tracker.litres)} l',
      // Los dos extremos, en corto. Escritos «Nada» y «2,5 litros» la leyenda
      // no cabía en media tarjeta y se partía en dos líneas —y las dos
      // rejillas juntas son unos 45 px de más, justo los que sacaban de
      // pantalla a la cuarta tarjeta del historial—. La unidad va una sola
      // vez, en el extremo alto, que es donde se lee.
      legendLow: '0',
      legendHigh: '2,5 l',
    );
  }

  /// Calendario del ejercicio, un nivel por punto de la valoración.
  factory _TrackerGrid.exercise({required List<TrackerDay> days}) {
    return _TrackerGrid(
      title: 'Actividad física',
      days: days,
      color: AppColors.exercise,
      levelOf: (tracker) => tracker.exercise,
      labelOf: (tracker) =>
          ExerciseLevel.fromValue(tracker.exercise)?.label ?? 'Sin valorar',
      // En corto por lo mismo que el agua, y con el mismo cero abajo: las dos
      // escalas arrancan en el mismo sitio y se leen como una sola.
      legendLow: '0',
      legendHigh: 'Mucho',
    );
  }

  /// Niveles de intensidad, sin contar el día vacío. Coinciden con los pasos
  /// de [DailyTracker] para que ninguna de las dos medidas tenga que reescalar.
  static const int _levels = DailyTracker.steps;

  /// Lado de la casilla y hueco entre casillas. [_cell] es el lado que se usa
  /// si hay sitio de sobra; [_minCell] el mínimo al que se puede encoger antes
  /// de que la rejilla deje de leerse.
  ///
  /// El tope de 11 no es por ancho sino por alto: la rejilla son siete filas,
  /// así que cada punto que crece la casilla son siete de tarjeta, y esta es
  /// una de las cuatro que tienen que caber juntas en el historial.
  static const double _cell = 11;
  static const double _minCell = 7;
  static const double _gap = 3;

  /// Lo mismo para las muestras de la leyenda, que se aprietan más que las
  /// casillas porque comparten fila con los dos textos.
  static const double _swatch = 10;
  static const double _minSwatch = 5;
  static const double _swatchGap = 2;

  final String title;

  /// El periodo entero, del día más antiguo al más reciente.
  final List<TrackerDay> days;

  /// Tono de la casilla llena. Los niveles intermedios se sacan bajándole la
  /// opacidad, no eligiendo colores nuevos: así la rampa siempre es la misma
  /// familia y funciona igual sobre carbón que sobre marfil.
  final Color color;

  final int Function(DailyTracker tracker) levelOf;
  final String Function(DailyTracker tracker) labelOf;
  final String legendLow;
  final String legendHigh;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title),
        const SizedBox(height: AppSpacing.sm),
        // Las semanas van en columnas, como en GitHub: cada fila es un día
        // de la semana, así que los lunes quedan siempre a la misma altura
        // y se ve de un vistazo si lo que falla son los fines de semana.
        //
        // El periodo entero tiene que verse sin desplazar: son ocho semanas
        // fijas y la gracia está en abarcarlas de un vistazo. Como no cabrían
        // a tamaño fijo en media pantalla, la casilla se calcula a partir del
        // ancho disponible en lugar de al revés.
        LayoutBuilder(
          builder: (context, constraints) {
            final weeks = _weeks();
            final cell = _cellFor(constraints.maxWidth, weeks.length);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final week in weeks)
                  Padding(
                    padding: const EdgeInsets.only(right: _gap),
                    child: Column(
                      children: [
                        for (var weekday = 1; weekday <= 7; weekday++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: _gap),
                            child: _Cell(
                              day: week[weekday],
                              size: cell,
                              color: color,
                              levelOf: levelOf,
                              labelOf: labelOf,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        // Con las dos rejillas lado a lado la leyenda dispone de media
        // pantalla, y las etiquetas tienen que caber enteras: son la escala de
        // la rejilla, y una escala a medias no dice nada. Por eso el texto va
        // más pequeño que el resto de rótulos y sin las versalitas de
        // `labelSmall` —cuyo espaciado de 1,2 está pensado para titulares en
        // mayúsculas—, y las muestras se encogen con lo que quede libre.
        //
        // Aun así hay anchos en los que no entra todo de una línea: con el
        // texto del sistema en grande, «2,5 litros» y «Nada» ya se comen media
        // tarjeta. Antes que recortarlos, la leyenda pasa a dos líneas —las
        // muestras debajo—, que ocupa un poco más de alto pero se lee entera.
        LayoutBuilder(
          builder: (context, constraints) {
            final style = _legendStyle(context);
            final width = constraints.maxWidth;
            final oneLine = _fitsOneLine(context, width, style);
            final swatch = _swatchFor(context, width, style, oneLine);
            final swatches = [
              for (var level = 0; level <= _levels; level++)
                Padding(
                  padding: const EdgeInsets.only(right: _swatchGap),
                  child: _Swatch(color: _shade(context, level), size: swatch),
                ),
            ];
            return _fitsOneLine(context, width, style)
                ? Row(
                    children: [
                      Text(legendLow, style: style),
                      const SizedBox(width: AppSpacing.xs),
                      ...swatches,
                      const SizedBox(width: AppSpacing.xs),
                      Text(legendHigh, style: style),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: swatches),
                      const SizedBox(height: AppSpacing.xs),
                      // Cada extremo en su línea: juntos volverían a robarse
                      // el ancho entre ellos y a recortarse, que es justo lo
                      // que se quería evitar al partir la leyenda. Cada uno
                      // lleva delante su muestra, porque apilados y a secas
                      // se leerían como una lista y no como los dos topes de
                      // la escala.
                      _LegendEnd(
                        color: _shade(context, 0),
                        size: swatch,
                        label: legendLow,
                        style: style,
                      ),
                      _LegendEnd(
                        color: _shade(context, _levels),
                        size: swatch,
                        label: legendHigh,
                        style: style,
                      ),
                    ],
                  );
          },
        ),
      ],
    );
  }

  /// Si la leyenda entera cabe en una línea de [width] con las muestras ya
  /// encogidas a [swatch]. Si no, quien la pinta la parte en dos.
  /// Se mide contra [_minSwatch], la muestra más pequeña admisible: si ni
  /// así entra todo de una línea, no hay encogimiento que lo arregle.
  bool _fitsOneLine(BuildContext context, double width, TextStyle? style) {
    if (!width.isFinite) return true;
    const count = _levels + 1;
    final needed =
        _labelsWidth(context, style) +
        count * (_minSwatch + _swatchGap) +
        2 * AppSpacing.xs;
    return needed <= width;
  }

  /// Lado de la muestra con el que la leyenda entera cabe en [width].
  ///
  /// Las etiquetas mandan: se mide lo que ocupan de verdad —con la escala de
  /// texto del sistema, que puede ser grande— y las muestras se reparten lo
  /// que sobre. Nunca bajan de [_minSwatch] ni suben de [_swatch]: por debajo
  /// no se distinguiría un tono de otro y la escala dejaría de explicarse.
  /// [oneLine] dice si va a caber todo en una línea, que cambia el reparto:
  /// compartiendo fila con los textos hay que descontarlos, y apilada la fila
  /// de muestras tiene el ancho entero para ella.
  double _swatchFor(
    BuildContext context,
    double width,
    TextStyle? style,
    bool oneLine,
  ) {
    if (!width.isFinite) return _swatch;
    const count = _levels + 1;
    // Cada muestra arrastra su hueco, más los dos separadores de los textos.
    final free = oneLine
        ? width -
              _labelsWidth(context, style) -
              count * _swatchGap -
              2 * AppSpacing.xs
        : width - count * _swatchGap;
    return (free / count).clamp(_minSwatch, _swatch);
  }

  /// Lo que ocupan las dos etiquetas juntas, ya pintadas con [style].
  double _labelsWidth(BuildContext context, TextStyle? style) {
    final scaler = MediaQuery.textScalerOf(context);
    var total = 0.0;
    for (final label in [legendLow, legendHigh]) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      total += painter.width;
    }
    return total;
  }

  /// Estilo de los extremos de la leyenda: más pequeño que cualquier rótulo
  /// de la caja y sin espaciado entre letras, que es lo que hace que quepan
  /// enteros en media pantalla.
  static TextStyle? _legendStyle(BuildContext context) {
    return Theme.of(context).textTheme.labelSmall?.copyWith(
      color: context.palette.textTertiary,
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    );
  }

  /// Lado de casilla con el que [weeks] columnas caben justo en [width].
  ///
  /// Se recorta por abajo a [_minCell]: por debajo de eso la rejilla deja de
  /// leerse, y más vale que se salga un poco de la caja a que no se distinga
  /// un día de otro. Por arriba se queda en [_cell] para que en una pantalla
  /// ancha las casillas no crezcan hasta parecer botones.
  static double _cellFor(double width, int weeks) {
    if (weeks <= 0 || !width.isFinite) return _cell;
    // Cada columna arrastra su hueco, incluida la última.
    final available = width - weeks * _gap;
    return (available / weeks).clamp(_minCell, _cell);
  }

  /// Reparte los días en semanas de lunes a domingo. Las semanas de los
  /// extremos salen incompletas —el periodo no empieza en lunes—, y los huecos
  /// se dejan en blanco en lugar de rellenarlos con días que no se pidieron.
  List<Map<int, TrackerDay?>> _weeks() {
    final weeks = <Map<int, TrackerDay?>>[];
    var current = <int, TrackerDay?>{};
    for (final day in days) {
      if (day.day.weekday == DateTime.monday && current.isNotEmpty) {
        weeks.add(current);
        current = <int, TrackerDay?>{};
      }
      current[day.day.weekday] = day;
    }
    if (current.isNotEmpty) weeks.add(current);
    return weeks;
  }

  Color _shade(BuildContext context, int level) =>
      shadeOf(context, color, level);

  /// Color de una casilla de nivel [level]. El cero es la pista de fondo: un
  /// día sin registro no es «poco», es que no hay dato.
  static Color shadeOf(BuildContext context, Color color, int level) {
    if (level <= 0) return context.palette.track;
    final steps = level.clamp(1, _levels) / _levels;
    // Ni el nivel más bajo baja del 25%: por debajo se confunde con el hueco.
    return color.withValues(alpha: 0.25 + 0.75 * steps);
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.day,
    required this.size,
    required this.color,
    required this.levelOf,
    required this.labelOf,
  });

  final TrackerDay? day;

  /// Lado de la casilla, que lo decide la rejilla según el ancho que tenga.
  final double size;

  final Color color;
  final int Function(DailyTracker tracker) levelOf;
  final String Function(DailyTracker tracker) labelOf;

  @override
  Widget build(BuildContext context) {
    final record = day;
    if (record == null) {
      // Hueco de una semana incompleta: ocupa sitio para no descuadrar la
      // rejilla, pero no se pinta ni responde al toque.
      return SizedBox(width: size, height: size);
    }

    final level = levelOf(record.tracker);
    return Tooltip(
      message: '${_dayLabel(record.day)}: ${labelOf(record.tracker)}',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: _TrackerGrid.shadeOf(context, color, level),
          // El redondeo acompaña al tamaño: una casilla pequeña con el radio
          // de una grande se convierte en un círculo.
          borderRadius: BorderRadius.circular(size / 4.5),
        ),
      ),
    );
  }

  static String _dayLabel(DateTime day) {
    final d = day.day.toString().padLeft(2, '0');
    final m = day.month.toString().padLeft(2, '0');
    return '$d/$m';
  }
}

/// Uno de los dos topes de la escala, con su muestra delante. Solo se usa
/// cuando la leyenda no cabe de una línea y hay que apilarla.
class _LegendEnd extends StatelessWidget {
  const _LegendEnd({
    required this.color,
    required this.size,
    required this.label,
    required this.style,
  });

  final Color color;
  final double size;
  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          _Swatch(color: color, size: size),
          const SizedBox(width: AppSpacing.xs),
          // Con el texto del sistema en grande la etiqueta llega a pedir casi
          // toda la mitad de la tarjeta: se le deja el resto de la fila entera
          // en lugar de dejar que empuje a la muestra fuera de la caja.
          Flexible(child: Text(label, style: style, softWrap: true)),
        ],
      ),
    );
  }
}

/// Muestra de la leyenda.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.size});

  final Color color;

  /// Lado de la muestra, que lo decide la leyenda según el ancho que tenga.
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size / 5),
      ),
    );
  }
}
