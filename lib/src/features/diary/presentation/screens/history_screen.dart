import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../foods/data/food_repository.dart';
import '../../data/diary_repository.dart';
import '../../domain/history_stats.dart';
import '../../domain/meal_entry.dart';
import '../controllers/history_controller.dart';
import '../widgets/add_entry_dialog.dart';
import '../widgets/calorie_chart.dart';
import '../widgets/macro_chart.dart';
import '../widgets/tracker_calendar.dart';
import 'records_screen.dart';

/// Registros pasados y estadísticas del periodo elegido.
///
/// El historial no es solo de lectura: desde aquí se corrige lo que se apuntó
/// mal o se olvidó apuntar en su momento, sin tener que viajar el registro
/// hasta ese día.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.repository,
    this.foodRepository,
    this.goal = 2000,
    this.onChanged,
  });

  final DiaryRepository repository;

  /// Catálogo del que autorrellenar al apuntar en un día pasado. Ver
  /// [AddEntryDialog].
  final FoodRepository? foodRepository;

  /// Objetivo de calorías con el que se traza la línea de referencia de la
  /// gráfica. Viene del perfil, igual que el del registro.
  final int goal;

  /// Aviso de que se ha tocado el diario, para que el registro se recargue.
  /// Es el camino de vuelta del que ya existía del registro al historial: si
  /// se corrige el día de hoy desde aquí, la otra pantalla está desfasada.
  final VoidCallback? onChanged;

  @override
  State<HistoryScreen> createState() => HistoryScreenState();
}

class HistoryScreenState extends State<HistoryScreen>
    with WidgetsBindingObserver {
  late final HistoryController _controller = HistoryController(
    repository: widget.repository,
  )..load();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// Recarga el historial. La usa el contenedor al volver desde el registro,
  /// donde se han podido añadir o borrar entradas.
  Future<void> refresh() => _controller.load();

  /// Al volver a primer plano se comprueba si mientras tanto ha cambiado el
  /// día. El aviso de medianoche del controlador no basta: con el aparato
  /// suspendido los temporizadores no corren, y una app que se deja abierta de
  /// noche vuelve por la mañana enseñando el día de ayer como si fuera hoy.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _controller.isStale) {
      _controller.load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  /// Apunta un alimento en [day]. El día llega ya decidido: o es el de la
  /// tarjeta que se ha pulsado, o el que se acaba de elegir en el calendario.
  Future<void> _addTo(DateTime day) async {
    final entry = await AddEntryDialog.show(
      context,
      // Al corregir un día pasado casi nunca se busca el desayuno primero, así
      // que no hay una comida más probable que otra: se abre en la primera y
      // el desplegable del diálogo hace el resto.
      type: MealType.values.first,
      day: day,
      foodRepository: widget.foodRepository,
    );
    if (entry == null) return;
    await _controller.add(entry);
    widget.onChanged?.call();
  }

  /// Elige un día del periodo y apunta en él. Es el camino para los días que
  /// no tienen ninguna tarjeta porque no se registró nada: son justo los que
  /// se olvidaron, así que tienen que ser alcanzables.
  Future<void> _addToOtherDay() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _controller.today,
      firstDate: _controller.firstDay,
      lastDate: _controller.today,
      helpText: 'Elige el día',
      cancelText: 'Cancelar',
      confirmText: 'Continuar',
    );
    if (day == null || !mounted) return;
    await _addTo(day);
  }

  /// Abre la lista de días registrados.
  ///
  /// Los datos siguen siendo de aquí: la otra pantalla se reconstruye con el
  /// mismo controlador, así que borrar o añadir desde dentro se refleja al
  /// momento y, al volver, el historial ya está al día sin recargar nada.
  void _openRecords() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => RecordsScreen(
            // Solo los días con algo apuntado: aquí se repasa lo registrado, y
            // el de hoy en blanco —que los gráficos sí pintan— no da nada que
            // corregir.
            days: _controller.stats.recordedDays,
            foodRepository: widget.foodRepository,
            onAdd: _addTo,
            onRemove: _remove,
          ),
        ),
      ),
    );
  }

  /// Borra una entrada de un día pasado, con opción de deshacer: el gesto de
  /// deslizar es fácil de hacer sin querer, y aquí se está tocando un día que
  /// ya no se tiene fresco en la cabeza.
  Future<void> _remove(MealEntry entry) async {
    await _controller.remove(entry.id);
    widget.onChanged?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${entry.name} borrado'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () async {
            await _controller.add(entry);
            widget.onChanged?.call();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final stats = _controller.stats;
        if (_controller.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (stats.isEmpty) {
          return ListView(
            padding: _padding,
            children: [
              _EmptyHistory(onAdd: _addToOtherDay),
              // Sin comidas apuntadas todavía puede haber agua o ejercicio:
              // se enseñan igual, que es lo poco que hay del periodo.
              if (stats.hasTrackerData) ...[
                const SizedBox(height: AppSpacing.md),
                TrackerCalendar(days: stats.trackerDays),
              ],
            ],
          );
        }
        return _HistoryOverview(
          stats: stats,
          goal: widget.goal,
          onOpenRecords: _openRecords,
        );
      },
    );
  }
}

/// Margen de la pantalla, común al periodo vacío y al que tiene datos.
const _padding = EdgeInsets.fromLTRB(
  AppSpacing.md,
  AppSpacing.md,
  AppSpacing.md,
  AppSpacing.lg,
);

/// Las cuatro tarjetas del periodo, en una pantalla y sin desplazar.
///
/// Es el motivo de que esto no sea una lista: el historial se mira de un
/// vistazo —cómo fue el periodo— y tener que arrastrar para ver la cuarta
/// tarjeta rompe esa lectura.
///
/// El reparto lo hace la propia columna. El calendario y el botón piden lo
/// que necesitan, que depende del tamaño de letra del sistema y de cuántos
/// días trae el periodo; lo que queda se lo llevan los dos gráficos, que son
/// los únicos que se leen igual a cualquier alto. Si no llega para sus
/// mínimos —pantalla muy corta, texto muy grande—, se deja desplazar antes
/// que recortarlos hasta que no se lean.
class _HistoryOverview extends StatelessWidget {
  const _HistoryOverview({
    required this.stats,
    required this.goal,
    required this.onOpenRecords,
  });

  final HistoryStats stats;
  final int goal;
  final VoidCallback onOpenRecords;

  /// El hueco de los gráficos se parte por la mitad: las dos tarjetas miden lo
  /// mismo. Van una encima de otra, con los mismos días y en las mismas
  /// columnas, y una más alta que la otra se lee como si pesara más cuando lo
  /// que se compara es justo lo de dentro.
  static const int _chartFlex = 1;

  @override
  Widget build(BuildContext context) {
    // Las tarjetas van pegadas con el hueco corto y no el largo: son cuatro, y
    // los 24 px de separar bloques se los comía el último hueco.
    const gap = SizedBox(height: AppSpacing.sm);
    // Lo que ocupan las dos zonas de barras en su mínimo. Es el umbral para
    // decidir si se estira o se desplaza, no la medida de las tarjetas: estas
    // añaden cabecera y leyenda, que piden lo suyo según el tamaño de letra.
    // Se queda corto a propósito —mide de menos, nunca de más—, así que en el
    // filo se estira y son las tarjetas las que ceden hasta su mínimo.
    const minCharts = CalorieChart.minChartHeight + MacroChart.minChartHeight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final fixed = [
          gap,
          TrackerCalendar(days: stats.trackerDays),
          gap,
          // Los días registrados ya no cuelgan de aquí: repasarlos y
          // corregirlos es una tarea aparte de mirar cómo va el periodo, y en
          // su propia pantalla caben varios de golpe.
          _RecordsButton(count: stats.trackedDays, onPressed: onOpenRecords),
        ];

        // Con el alto acotado los gráficos se estiran y la columna cuadra
        // exactamente con la pantalla; sin acotar —la rama de desplazar— cada
        // uno se queda en su mínimo y la columna crece lo que haga falta.
        Widget column({required bool expand}) => Padding(
          padding: _padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              _maybeFlexible(
                expand: expand,
                flex: _chartFlex,
                child: CalorieChart(
                  days: stats.days,
                  goal: goal,
                  expand: expand,
                ),
              ),
              gap,
              // Debajo de las calorías: primero cuánto se comió, después de qué
              // estaba hecho.
              _maybeFlexible(
                expand: expand,
                flex: _chartFlex,
                child: MacroChart(days: stats.days, expand: expand),
              ),
              ...fixed,
            ],
          ),
        );

        // Se mide contra el hueco real: lo que no son gráficos ocupa lo que
        // ocupa, y si con ello los gráficos no llegan a su mínimo, no cabe.
        final room = constraints.maxHeight - _padding.vertical;
        if (!constraints.hasBoundedHeight || room < minCharts) {
          return SingleChildScrollView(child: column(expand: false));
        }
        return column(expand: true);
      },
    );
  }

  /// Reparte alto al gráfico solo cuando hay alto que repartir. Desplazando no
  /// lo hay: un [Flexible] dentro de una columna sin acotar reventaría.
  static Widget _maybeFlexible({
    required bool expand,
    required int flex,
    required Widget child,
  }) {
    if (!expand) return child;
    // Ajustado y no holgado: es lo que garantiza que las dos tarjetas midan
    // exactamente lo mismo. Holgado cada una se quedaría en lo que pidiera su
    // contenido —que no es igual: la de macros lleva leyenda y la de calorías
    // no— y volverían a descuadrarse aun repartiendo a partes iguales.
    return Flexible(flex: flex, fit: FlexFit.tight, child: child);
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64),
      child: Column(
        children: [
          Icon(Icons.insights_outlined, size: 40, color: palette.textTertiary),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Todavía no hay registros',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'en este periodo.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: palette.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          // Un periodo vacío no tiene por qué quedarse vacío: puede ser que no
          // se registrara nada, y desde aquí se puede rellenar hacia atrás.
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Añadir a otro día'),
          ),
        ],
      ),
    );
  }
}

/// Entrada a la pantalla de registros, con cuántos días esperan dentro.
///
/// Es lo último del historial a propósito: primero se ve cómo fue el periodo,
/// y quien quiera bajar al día a día entra desde aquí.
class _RecordsButton extends StatelessWidget {
  const _RecordsButton({required this.count, required this.onPressed});

  /// Días registrados en el periodo. Va en el propio botón porque es lo que
  /// decide si merece la pena entrar.
  final int count;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: onPressed,
        leading: Icon(
          Icons.receipt_long_outlined,
          color: theme.colorScheme.primary,
        ),
        title: Text('Registros', style: theme.textTheme.titleSmall),
        subtitle: Text(
          count == 1 ? '1 día registrado' : '$count días registrados',
          style: theme.textTheme.bodySmall?.copyWith(
            color: palette.textTertiary,
          ),
        ),
        trailing: Icon(Icons.chevron_right, color: palette.textTertiary),
      ),
    );
  }
}
