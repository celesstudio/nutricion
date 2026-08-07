import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/app/home_shell.dart';
import 'package:nutricion/src/features/diary/data/diary_repository.dart';
import 'package:nutricion/src/features/diary/domain/daily_summary.dart';
import 'package:nutricion/src/features/diary/domain/daily_tracker.dart';
import 'package:nutricion/src/features/diary/domain/history_stats.dart';
import 'package:nutricion/src/features/diary/domain/meal_entry.dart';
import 'package:nutricion/src/features/diary/presentation/screens/history_screen.dart';
import 'package:nutricion/src/features/diary/presentation/screens/records_screen.dart';
import 'package:nutricion/src/features/diary/presentation/widgets/calorie_chart.dart';
import 'package:nutricion/src/features/diary/presentation/widgets/macro_chart.dart';
import 'package:nutricion/src/features/diary/presentation/widgets/tracker_calendar.dart';
import 'package:nutricion/src/features/profile/data/profile_repository.dart';

MealEntry entry(
  String id, {
  required DateTime date,
  int calories = 100,
  double protein = 10,
}) {
  return MealEntry(
    id: id,
    name: 'Alimento $id',
    type: MealType.lunch,
    calories: calories,
    date: date,
    protein: protein,
  );
}

void main() {
  group('HistoryStats', () {
    test('agrupa las entradas por día y ordena de reciente a antiguo', () {
      final stats = HistoryStats.fromEntries([
        entry('1', date: DateTime(2026, 8, 3), calories: 200),
        entry('2', date: DateTime(2026, 8, 5), calories: 300),
        entry('3', date: DateTime(2026, 8, 5), calories: 100),
      ], today: DateTime(2026, 8, 5));

      expect(stats.days.map((d) => d.day.day), [5, 3]);
      expect(stats.days.first.summary.calories, 400);
      expect(stats.trackedDays, 2);
    });

    test('promedia solo sobre los días con registro', () {
      final stats = HistoryStats.fromEntries([
        entry('1', date: DateTime(2026, 8, 4), calories: 200, protein: 20),
        entry('2', date: DateTime(2026, 8, 5), calories: 400, protein: 40),
      ], today: DateTime(2026, 8, 5));

      expect(stats.averageCalories, 300);
      expect(stats.averageProtein, 30);
    });

    test('el calendario cubre el periodo entero, con días y sin ellos', () {
      final stats = HistoryStats.fromEntries(
        [entry('1', date: DateTime(2026, 8, 5))],
        today: DateTime(2026, 8, 5),
        from: DateTime(2026, 8, 3),
        trackers: {
          '2026-08-03': const DailyTracker(waterMl: 1000, exercise: 3),
        },
      );

      // Tres días del 3 al 5, aunque solo uno tenga marcador y otro comida.
      expect(stats.trackerDays.map((d) => d.day.day), [3, 4, 5]);
      expect(stats.trackerDays.first.tracker.waterMl, 1000);
      expect(stats.trackerDays.first.tracker.exercise, 3);
      // Los días sin marcador valen cero, no nulo.
      expect(stats.trackerDays[1].tracker.waterMl, 0);
      expect(stats.hasTrackerData, isTrue);
    });

    test('sin comidas pero con agua el calendario sigue en pie', () {
      final stats = HistoryStats.fromEntries(
        const [],
        today: DateTime(2026, 8, 5),
        from: DateTime(2026, 8, 4),
        trackers: {'2026-08-04': const DailyTracker(waterMl: 500)},
      );

      expect(stats.isEmpty, isTrue);
      expect(stats.hasTrackerData, isTrue);
      expect(stats.trackerDays, hasLength(2));
    });

    test('un periodo sin marcadores no tiene nada que pintar', () {
      final stats = HistoryStats.fromEntries(
        [entry('1', date: DateTime(2026, 8, 5))],
        today: DateTime(2026, 8, 5),
        from: DateTime(2026, 8, 4),
      );

      expect(stats.trackerDays, hasLength(2));
      expect(stats.hasTrackerData, isFalse);
    });

    test('el día más alto es el de más calorías', () {
      final stats = HistoryStats.fromEntries([
        entry('1', date: DateTime(2026, 8, 3), calories: 900),
        entry('2', date: DateTime(2026, 8, 5), calories: 400),
      ], today: DateTime(2026, 8, 5));

      expect(stats.bestDay!.summary.calories, 900);
      expect(stats.bestDay!.day.day, 3);
    });

    test('la racha cuenta los días consecutivos hasta hoy', () {
      final stats = HistoryStats.fromEntries([
        entry('1', date: DateTime(2026, 8, 5)),
        entry('2', date: DateTime(2026, 8, 4)),
        entry('3', date: DateTime(2026, 8, 3)),
        // Hueco el día 2: la racha se corta aquí.
        entry('4', date: DateTime(2026, 8, 1)),
      ], today: DateTime(2026, 8, 5));

      expect(stats.currentStreak, 3);
    });

    test('la racha sobrevive a que hoy aún no se haya registrado nada', () {
      final stats = HistoryStats.fromEntries([
        entry('1', date: DateTime(2026, 8, 4)),
        entry('2', date: DateTime(2026, 8, 3)),
      ], today: DateTime(2026, 8, 5));

      expect(stats.currentStreak, 2);
    });

    test('la racha es cero si el último registro es más viejo que ayer', () {
      final stats = HistoryStats.fromEntries([
        entry('1', date: DateTime(2026, 8, 2)),
      ], today: DateTime(2026, 8, 5));

      expect(stats.currentStreak, 0);
    });

    test('sin entradas queda vacío', () {
      final stats = HistoryStats.fromEntries([], today: DateTime(2026, 8, 5));

      expect(stats.isEmpty, isTrue);
      expect(stats.bestDay, isNull);
      expect(stats.averageCalories, 0);
    });
  });

  group('entriesBetween', () {
    test('devuelve los días del rango, ambos extremos incluidos', () async {
      final repository = InMemoryDiaryRepository(
        seed: [
          entry('1', date: DateTime(2026, 8, 1)),
          entry('2', date: DateTime(2026, 8, 3)),
          entry('3', date: DateTime(2026, 8, 5)),
          entry('4', date: DateTime(2026, 8, 6)),
        ],
      );

      final entries = await repository.entriesBetween(
        DateTime(2026, 8, 3),
        DateTime(2026, 8, 5),
      );

      expect(entries.map((e) => e.id), ['2', '3']);
    });
  });

  group('HistoryScreen', () {
    testWidgets('las cuatro tarjetas caben en un móvil sin desplazar', (
      tester,
    ) async {
      // Un móvil corriente, no la ventana de prueba de serie: lo que se mide
      // es justo que quepan en una pantalla real.
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final today = DateTime.now();
      final repository = InMemoryDiaryRepository(
        seed: [
          for (var i = 0; i < 7; i++)
            entry('$i', date: today.subtract(Duration(days: i))),
        ],
      );
      await repository.saveTracker(
        today,
        const DailyTracker(waterMl: 1500, exercise: 4),
      );

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: HistoryScreen(repository: repository))),
      );
      await tester.pumpAndSettle();

      // Las cuatro están pintadas y la última termina dentro de la pantalla:
      // si alguna crece, esto se cae antes que el diseño.
      final alto = tester.getSize(find.byType(HistoryScreen)).height;
      for (final card in [
        find.byType(CalorieChart),
        find.byType(MacroChart),
        find.byType(TrackerCalendar),
      ]) {
        expect(card, findsOneWidget);
      }
      expect(find.text('Registros'), findsOneWidget);
      expect(tester.getBottomLeft(find.text('Registros')).dy, lessThan(alto));
      // Y caben de verdad, no porque se pueda arrastrar: en un móvil normal el
      // historial no tiene nada que desplazar.
      expect(find.byType(Scrollable), findsNothing);
    });

    testWidgets('muestra los calendarios de agua y actividad', (tester) async {
      final today = DateTime.now();
      final repository = InMemoryDiaryRepository(
        seed: [entry('1', date: today)],
      );
      await repository.saveTracker(
        today,
        const DailyTracker(waterMl: 1500, exercise: 4),
      );

      await tester.pumpWidget(
        MaterialApp(home: HistoryScreen(repository: repository)),
      );
      await tester.pumpAndSettle();

      // Sin arrastrar: con datos el historial cabe entero en la pantalla, que
      // es justo lo que se pretende.
      // SectionHeader pinta los títulos en versalitas.
      expect(find.text('AGUA'), findsOneWidget);
      expect(find.text('ACTIVIDAD FÍSICA'), findsOneWidget);
      // Las dos rejillas comparten una sola caja.
      expect(find.byType(TrackerCalendar), findsOneWidget);
    });

    testWidgets('sin comidas pero con agua enseña los calendarios', (
      tester,
    ) async {
      final repository = InMemoryDiaryRepository();
      await repository.saveTracker(
        DateTime.now(),
        const DailyTracker(waterMl: 750),
      );

      await tester.pumpWidget(
        MaterialApp(home: HistoryScreen(repository: repository)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Todavía no hay registros'), findsOneWidget);
      expect(find.text('AGUA'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('ACTIVIDAD FÍSICA'), findsOneWidget);
    });

    testWidgets('sin registros avisa de que el periodo está vacío', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: HistoryScreen(repository: InMemoryDiaryRepository())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Todavía no hay registros'), findsOneWidget);
    });

    testWidgets('un periodo vacío deja apuntar en un día pasado', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: HistoryScreen(repository: InMemoryDiaryRepository())),
      );
      await tester.pumpAndSettle();

      // Aunque no haya nada que enseñar, se puede rellenar hacia atrás: es
      // justo el caso de haberse olvidado de registrar.
      expect(find.text('Añadir a otro día'), findsOneWidget);
    });

    testWidgets('borrar un alimento de un día pasado lo quita del total', (
      tester,
    ) async {
      final today = DateTime.now();
      final ayer = today.subtract(const Duration(days: 1));
      final repository = InMemoryDiaryRepository(
        seed: [
          entry('1', date: ayer, calories: 500),
          entry('2', date: ayer, calories: 300),
        ],
      );
      var changed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HistoryScreen(
              repository: repository,
              onChanged: () => changed = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Los días viven ahora en su propia pantalla, a la que se entra desde
      // el botón del final del historial, que se ve sin arrastrar.
      await tester.tap(find.text('Registros'));
      await tester.pumpAndSettle();

      // El día empieza con los dos alimentos sumados.
      expect(find.text('800 kcal'), findsWidgets);

      // Se abre el día y se desliza el primero para borrarlo.
      await tester.tap(find.byType(ExpansionTile).first);
      await tester.pumpAndSettle();
      await tester.drag(find.text('Alimento 1'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(await repository.entriesFor(ayer), hasLength(1));
      // Y el registro se entera de que hay que recargarse.
      expect(changed, isTrue);
    });

    testWidgets('deshacer devuelve el alimento borrado', (tester) async {
      final ayer = DateTime.now().subtract(const Duration(days: 1));
      final repository = InMemoryDiaryRepository(
        seed: [entry('1', date: ayer, calories: 500)],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HistoryScreen(repository: repository)),
        ),
      );
      await tester.pumpAndSettle();

      // Los días viven ahora en su propia pantalla, tras el botón del final,
      // que se ve sin arrastrar.
      await tester.tap(find.text('Registros'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ExpansionTile).first);
      await tester.pumpAndSettle();
      await tester.drag(find.text('Alimento 1'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(await repository.entriesFor(ayer), isEmpty);

      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();

      expect(await repository.entriesFor(ayer), hasLength(1));
    });

    testWidgets('cada día abierto ofrece apuntar en él', (tester) async {
      final ayer = DateTime.now().subtract(const Duration(days: 1));
      final repository = InMemoryDiaryRepository(
        seed: [entry('1', date: ayer, calories: 500)],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HistoryScreen(repository: repository)),
        ),
      );
      await tester.pumpAndSettle();

      // Cerrado no estorba; abierto ofrece añadir a ese día concreto, sin
      // pasar por el calendario.
      expect(find.text('Añadir a este día'), findsNothing);

      // Los días viven ahora en su propia pantalla, tras el botón del final,
      // que se ve sin arrastrar.
      await tester.tap(find.text('Registros'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ExpansionTile).first);
      await tester.pumpAndSettle();

      expect(find.text('Añadir a este día'), findsOneWidget);
    });
  });

  group('RecordsScreen', () {
    testWidgets('cuatro días caben en la pantalla sin desplazar', (
      tester,
    ) async {
      final hoy = DateTime.now();
      final days = [
        for (var i = 0; i < 4; i++)
          DayRecord(
            day: hoy.subtract(Duration(days: i)),
            summary: DailySummary.fromEntries([
              entry('$i', date: hoy.subtract(Duration(days: i))),
            ]),
            entries: [entry('$i', date: hoy.subtract(Duration(days: i)))],
          ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: RecordsScreen(
            days: days,
            onAdd: (_) async {},
            onRemove: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Las cuatro cabeceras están pintadas y ninguna se sale por abajo: es
      // el motivo de que la tarjeta sea estrecha.
      final tiles = find.byType(DayTile);
      expect(tiles, findsNWidgets(4));
      final alto = tester.getSize(find.byType(MaterialApp)).height;
      expect(tester.getBottomLeft(tiles.last).dy, lessThan(alto));
    });
  });

  group('HomeShell', () {
    testWidgets('el navbar alterna entre registro e historial', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: HomeShell(
            repository: InMemoryDiaryRepository(),
            profileRepository: InMemoryProfileRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      // Ambas páginas se construyen; la visible es la primera.
      expect(find.text('Objetivo'), findsOneWidget);

      // El destino del navbar, no el título del AppBar.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Historial'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Todavía no hay registros'), findsOneWidget);
    });

    testWidgets('arrastrar de lado pasa de una pantalla a la otra', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: HomeShell(
            repository: InMemoryDiaryRepository(),
            profileRepository: InMemoryProfileRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Objetivo'), findsOneWidget);

      // Arrastrar hacia la izquierda desde el registro lleva al historial.
      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
      await tester.pumpAndSettle();

      expect(find.text('Todavía no hay registros'), findsOneWidget);
      // Y la barra inferior acompaña al arrastre.
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );

      // Y de vuelta.
      await tester.fling(find.byType(PageView), const Offset(400, 0), 1000);
      await tester.pumpAndSettle();

      expect(find.text('Objetivo'), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
    });

    testWidgets('la barra superior es la misma en las dos pestañas', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: HomeShell(
            repository: InMemoryDiaryRepository(),
            profileRepository: InMemoryProfileRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      void expectTopBar() {
        // Un solo AppBar en toda la app: las pantallas ya no traen el suyo.
        expect(find.byType(AppBar), findsOneWidget);
        // A la izquierda va el icono de la app, no un botón de ajustes.
        expect(find.byIcon(Icons.settings_outlined), findsNothing);
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byType(Image),
          ),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.account_circle_outlined), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.textContaining('CelesStudio'),
          ),
          findsOneWidget,
        );
      }

      expectTopBar();

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Historial'),
        ),
      );
      await tester.pumpAndSettle();

      // Cambiar de pestaña no altera la barra.
      expectTopBar();
    });

    testWidgets('el diario no ofrece navegación entre días', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: HomeShell(
            repository: InMemoryDiaryRepository(),
            profileRepository: InMemoryProfileRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.chevron_left), findsNothing);
      expect(find.byIcon(Icons.chevron_right), findsNothing);
    });
  });
}
