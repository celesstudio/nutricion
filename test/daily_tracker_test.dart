import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/core/theme/app_theme.dart';
import 'package:nutricion/src/features/diary/data/diary_repository.dart';
import 'package:nutricion/src/features/diary/domain/daily_tracker.dart';
import 'package:nutricion/src/features/diary/presentation/controllers/diary_controller.dart';
import 'package:nutricion/src/features/diary/presentation/screens/diary_screen.dart';
import 'package:nutricion/src/features/diary/presentation/widgets/goal_header.dart';
import 'package:nutricion/src/features/diary/presentation/widgets/water_dialog.dart';

void main() {
  group('DailyTracker', () {
    test('los litros salen de los mililitros bebidos', () {
      expect(const DailyTracker(waterMl: 0).litres, 0);
      expect(const DailyTracker(waterMl: 2500).litres, 2.5);
      expect(const DailyTracker(waterMl: 250).litres, 0.25);
    });

    test('cada botella de la fila es medio litro', () {
      expect(const DailyTracker(waterMl: 0).waterSteps, 0);
      expect(const DailyTracker(waterMl: 500).waterSteps, 1);
      expect(const DailyTracker(waterMl: 2500).waterSteps, 5);
    });

    test('media botella no llena un icono', () {
      // 750 ml es botella y media: se pinta una llena, no dos.
      expect(const DailyTracker(waterMl: 750).waterSteps, 1);
      expect(const DailyTracker(waterMl: 250).waterSteps, 0);
    });

    test('pasarse del tope no desborda la fila', () {
      expect(const DailyTracker(waterMl: 6000).waterSteps, 5);
    });

    test('los litros se escriben con coma y sin ceros de relleno', () {
      expect(formatLitres(2), '2');
      expect(formatLitres(1.5), '1,5');
      expect(formatLitres(0.25), '0,25');
      expect(formatLitres(0), '0');
    });

    test('las medidas de agua son vaso, media botella y litro', () {
      expect(WaterServing.glass.millilitres, 250);
      expect(WaterServing.bottle.millilitres, 500);
      expect(WaterServing.litre.millilitres, 1000);
      expect(WaterServing.glass.amountLabel, '250 ml');
      expect(WaterServing.bottle.amountLabel, '0,5 litros');
      expect(WaterServing.litre.amountLabel, '1 litro');
    });

    test('cada nivel de ejercicio tiene nombre', () {
      expect(ExerciseLevel.fromValue(3)?.label, 'Normal');
      expect(ExerciseLevel.fromValue(0), isNull);
      expect(ExerciseLevel.fromValue(9), isNull);
    });
  });

  group('DiaryController', () {
    late InMemoryDiaryRepository repository;
    late DiaryController controller;

    setUp(() async {
      repository = InMemoryDiaryRepository();
      controller = DiaryController(
        repository: repository,
        now: () => DateTime(2026, 8, 6),
      );
      await controller.load();
    });

    tearDown(() => controller.dispose());

    test('arranca con los marcadores a cero', () {
      expect(controller.tracker.waterMl, 0);
      expect(controller.tracker.exercise, 0);
    });

    test('el agua se fija al total que devuelve el diálogo', () async {
      await controller.setWater(750);
      expect(controller.tracker.waterMl, 750);

      // Volver a guardar reemplaza, no suma: cerrar dos veces el diálogo no
      // puede contar el agua por duplicado.
      await controller.setWater(750);
      expect(controller.tracker.waterMl, 750);
    });

    test('el agua no baja de cero ni pasa del tope diario', () async {
      await controller.setWater(-500);
      expect(controller.tracker.waterMl, 0);

      await controller.setWater(999999);
      expect(controller.tracker.waterMl, 10000);
    });

    test('valorar el ejercicio guarda el nivel', () async {
      await controller.setExercise(4);
      expect(controller.tracker.exercise, 4);
    });

    test('repetir la valoración puesta la retira', () async {
      await controller.setExercise(4);
      await controller.setExercise(4);

      expect(controller.tracker.exercise, 0);
    });

    test('los marcadores se guardan en el repositorio', () async {
      await controller.setWater(1250);

      final saved = await repository.trackerFor(DateTime(2026, 8, 6));
      expect(saved.waterMl, 1250);
    });

    test('recargar recupera lo guardado', () async {
      await controller.setExercise(5);
      await controller.load();

      expect(controller.tracker.exercise, 5);
    });

    test('los marcadores son de cada día', () async {
      await controller.setWater(2000);

      final other = await repository.trackerFor(DateTime(2026, 8, 7));
      expect(other.waterMl, 0);
    });
  });

  group('cabecera', () {
    // Con el diálogo abierto hay dos marcadores en pantalla (el de la
    // cabecera y el del propio diálogo): los finders se acotan a uno u otro
    // para no contar los iconos y los rótulos por duplicado.
    Finder inHeader(String text) =>
        find.descendant(of: find.byType(GoalHeader), matching: find.text(text));

    Finder headerIcon(IconData icon) => find.descendant(
      of: find.byType(GoalHeader),
      matching: find.byIcon(icon),
    );

    Future<void> pumpDiary(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: DiaryScreen(repository: InMemoryDiaryRepository()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('pinta cinco iconos por marcador', (tester) async {
      await pumpDiary(tester);

      // Sin registrar nada, los diez iconos están en su versión hueca.
      expect(headerIcon(Icons.local_drink_outlined), findsNWidgets(5));
      expect(headerIcon(Icons.fitness_center_outlined), findsNWidgets(5));
    });

    testWidgets('tocar los iconos ya no cambia el marcador', (tester) async {
      await pumpDiary(tester);

      await tester.tap(headerIcon(Icons.local_drink_outlined).at(1));
      await tester.pumpAndSettle();

      // El toque abre el diálogo en lugar de registrar de golpe: la cabecera
      // sigue a cero hasta que se guarde ahí.
      expect(find.text('Agua'), findsOneWidget);
      expect(inHeader('0 litros'), findsOneWidget);
    });

    testWidgets('el diálogo del agua suma por medidas y guarda', (
      tester,
    ) async {
      await pumpDiary(tester);

      await tester.tap(headerIcon(Icons.local_drink_outlined).first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Media botella'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vaso'));
      await tester.pumpAndSettle();

      // 500 + 250 dentro del diálogo, antes de guardar. El total va en un
      // Text.rich (cifra y unidad con estilos distintos), así que se busca la
      // cadena completa que compone.
      expect(find.text('0,75 litros', findRichText: true), findsOneWidget);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(inHeader('0,75 litros'), findsOneWidget);
      // Botella y media larga: solo un icono lleno.
      expect(headerIcon(Icons.local_drink), findsNWidgets(1));
    });

    testWidgets('el total del diálogo se mide con la tipografía grande', (
      tester,
    ) async {
      await pumpDiary(tester);

      await tester.tap(headerIcon(Icons.local_drink_outlined).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Litro'));
      await tester.pumpAndSettle();

      // La unidad va en un span pequeño dentro de la cifra grande. Si el
      // estilo mayor no está en el widget, la línea se mide con el pequeño y
      // el "litros" sale recortado.
      final candidates = find.descendant(
        of: find.byType(WaterDialog),
        matching: find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText() == '1 litros',
        ),
      );
      final heights = tester
          .widgetList<RichText>(candidates)
          .map((w) => (w.text as TextSpan).style?.fontSize ?? 0);
      final expected = Theme.of(
        tester.element(find.byType(WaterDialog)),
      ).textTheme.headlineLarge?.fontSize;

      expect(heights, contains(expected));
    });

    testWidgets('el diálogo del ejercicio valora el día', (tester) async {
      await pumpDiary(tester);

      await tester.tap(headerIcon(Icons.fitness_center_outlined).first);
      await tester.pumpAndSettle();
      expect(find.text('Sin valorar'), findsOneWidget);

      // La cuarta mancuerna del diálogo: "Bastante". Se busca dentro del
      // diálogo, que la cabecera de detrás tiene otras cinco.
      final dialogDumbbells = find.descendant(
        of: find.byType(Dialog),
        matching: find.byIcon(Icons.fitness_center_outlined),
      );
      await tester.tap(dialogDumbbells.at(3));
      await tester.pumpAndSettle();
      expect(find.text('Entrenamiento serio'), findsOneWidget);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(headerIcon(Icons.fitness_center), findsNWidgets(4));
      expect(inHeader('Bastante'), findsOneWidget);
    });

    testWidgets('cerrar el diálogo sin guardar no cambia nada', (tester) async {
      await pumpDiary(tester);

      await tester.tap(headerIcon(Icons.local_drink_outlined).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Litro'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      expect(inHeader('0 litros'), findsOneWidget);
      expect(headerIcon(Icons.local_drink), findsNothing);
    });
  });
}
