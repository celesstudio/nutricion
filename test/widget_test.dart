import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/features/diary/data/diary_repository.dart';
import 'package:nutricion/src/features/diary/domain/daily_summary.dart';
import 'package:nutricion/src/features/diary/domain/meal_entry.dart';
import 'package:nutricion/src/features/diary/presentation/controllers/diary_controller.dart';
import 'package:nutricion/src/core/theme/app_theme.dart';
import 'package:nutricion/src/features/diary/presentation/screens/diary_screen.dart';
import 'package:nutricion/src/features/profile/domain/profile.dart';

void main() {
  testWidgets(
    'con el tema de marca la rejilla sigue cabiendo en pantalla baja',
    (tester) async {
      // Los otros casos montan un MaterialApp sin tema: no verían un desborde
      // causado por la tipografía de marca, que es más alta que la de Material.
      tester.view.physicalSize = const Size(1080, 1560);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final today = DateTime.now();
      final repository = InMemoryDiaryRepository(
        seed: [
          for (final type in MealType.values)
            for (var i = 0; i < 6; i++)
              MealEntry(
                id: '${type.name}$i',
                name: 'Alimento larguísimo de nombre $i',
                type: type,
                calories: 1250,
                date: today,
              ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(body: DiaryScreen(repository: repository)),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      for (final type in MealType.values) {
        expect(find.text(type.label.toUpperCase()), findsOneWidget);
      }
    },
  );

  testWidgets('muestra las cuatro comidas a la vez, sin desplazarse', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiaryScreen(repository: InMemoryDiaryRepository()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Las cuatro cajas caben en pantalla: no hace falta ningún scroll.
    for (final type in MealType.values) {
      // El rótulo de la caja va en versalitas.
      expect(find.text(type.label.toUpperCase()), findsOneWidget);
    }
  });

  testWidgets('la rejilla cabe en una pantalla baja sin desbordar', (
    tester,
  ) async {
    // Un viewport corto es donde una rejilla de proporción fija reventaría.
    tester.view.physicalSize = const Size(1080, 1600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiaryScreen(repository: InMemoryDiaryRepository()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // pumpAndSettle habría propagado cualquier excepción de overflow.
    expect(tester.takeException(), isNull);
    for (final type in MealType.values) {
      // El rótulo de la caja va en versalitas.
      expect(find.text(type.label.toUpperCase()), findsOneWidget);
    }
  });

  testWidgets('muchos alimentos se desplazan dentro de su caja', (
    tester,
  ) async {
    final today = DateTime.now();
    final repository = InMemoryDiaryRepository(
      seed: [
        for (var i = 0; i < 12; i++)
          MealEntry(
            id: '$i',
            name: 'Alimento $i',
            type: MealType.breakfast,
            calories: 50,
            date: today,
          ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DiaryScreen(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();

    // La caja no crece: absorbe el exceso con su propio scroll y las otras
    // tres comidas siguen en pantalla.
    expect(tester.takeException(), isNull);
    expect(find.text('CENA'), findsOneWidget);
    // El total de la caja se compone de la cifra y su unidad.
    expect(find.text('600 kcal', findRichText: true), findsOneWidget);
  });

  testWidgets('las comidas van en el orden pedido', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiaryScreen(repository: InMemoryDiaryRepository()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(MealType.values.map((t) => t.label), [
      'Desayuno',
      'Comida',
      'Cena',
      'Otros',
    ]);
  });

  testWidgets('añadir un alimento suma sus calorías al resumen', (
    tester,
  ) async {
    final today = DateTime.now();
    final repository = InMemoryDiaryRepository(
      seed: [
        MealEntry(
          id: '1',
          name: 'Avena',
          type: MealType.breakfast,
          calories: 350,
          date: today,
          protein: 12,
          carbs: 60,
          fat: 7,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DiaryScreen(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Avena'), findsOneWidget);
    // "350" sale dos veces: en el anillo del objetivo y en la fila del
    // alimento dentro de su caja.
    expect(find.text('350'), findsNWidgets(2));
    // Total del desayuno: cifra y unidad van en el mismo texto compuesto.
    expect(find.text('350 kcal', findRichText: true), findsOneWidget);
    // Sin repositorio de perfil el objetivo es el del perfil de partida.
    final remaining = Profile.initial.calorieGoal - 350;
    expect(find.text('Te quedan $remaining kcal'), findsOneWidget);
  });

  test('el diario recarga sobre el día que marque el reloj', () async {
    var now = DateTime(2026, 8, 5, 23, 50);
    final repository = InMemoryDiaryRepository(
      seed: [
        MealEntry(
          id: '1',
          name: 'Cena',
          type: MealType.dinner,
          calories: 500,
          date: DateTime(2026, 8, 5),
        ),
      ],
    );
    final controller = DiaryController(repository: repository, now: () => now);

    await controller.load();
    expect(controller.summary.calories, 500);

    // Pasa la medianoche con la app abierta: el diario arranca en blanco
    // sin tener que reiniciar nada.
    now = DateTime(2026, 8, 6, 0, 10);
    await controller.load();

    expect(controller.day.day, 6);
    expect(controller.summary.calories, 0);
  });

  group('día anterior', () {
    test('retroceder un día carga lo apuntado la víspera', () async {
      final now = DateTime(2026, 8, 6, 0, 30);
      final repository = InMemoryDiaryRepository(
        seed: [
          MealEntry(
            id: '1',
            name: 'Cena tardía',
            type: MealType.dinner,
            calories: 700,
            date: DateTime(2026, 8, 5, 23, 40),
          ),
        ],
      );
      final controller = DiaryController(repository: repository, now: () => now);

      await controller.load();
      expect(controller.isToday, isTrue);
      expect(controller.summary.calories, 0);

      await controller.previousDay();

      expect(controller.isToday, isFalse);
      expect(controller.day.day, 5);
      expect(controller.summary.calories, 700);
    });

    test('lo que se apunta en el día anterior se guarda en ese día', () async {
      final now = DateTime(2026, 8, 6, 0, 30);
      final repository = InMemoryDiaryRepository();
      final controller = DiaryController(repository: repository, now: () => now);

      await controller.load();
      await controller.previousDay();
      await controller.add(
        MealEntry(
          id: '1',
          name: 'Cena',
          type: MealType.dinner,
          calories: 600,
          date: controller.day,
        ),
      );

      expect(controller.summary.calories, 600);
      // Y hoy sigue en blanco: la cena no se ha colado en el día nuevo.
      await controller.goToToday();
      expect(controller.isToday, isTrue);
      expect(controller.summary.calories, 0);
    });

    test('no se puede pasar de hoy ni retroceder sin límite', () async {
      final now = DateTime(2026, 8, 6, 12, 0);
      final controller = DiaryController(
        repository: InMemoryDiaryRepository(),
        now: () => now,
      );

      await controller.load();
      await controller.nextDay();
      expect(controller.dayOffset, 0);

      for (var i = 0; i < DiaryController.maxDayOffset + 5; i++) {
        await controller.previousDay();
      }
      expect(controller.dayOffset, DiaryController.maxDayOffset);
      expect(controller.canGoBack, isFalse);
    });

    test('recargar en el día anterior no lo devuelve a hoy', () async {
      var now = DateTime(2026, 8, 6, 0, 30);
      final controller = DiaryController(
        repository: InMemoryDiaryRepository(),
        now: () => now,
      );

      await controller.load();
      await controller.previousDay();
      // Pasa un rato dentro del mismo día: el desplazamiento se mantiene.
      now = DateTime(2026, 8, 6, 1, 15);
      await controller.load();

      expect(controller.day.day, 5);
      expect(controller.isToday, isFalse);
    });
  });

  testWidgets('la flecha de la fecha lleva al día anterior', (tester) async {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final repository = InMemoryDiaryRepository(
      seed: [
        MealEntry(
          id: '1',
          name: 'Cena de anoche',
          type: MealType.dinner,
          calories: 700,
          date: yesterday,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DiaryScreen(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Cena de anoche'), findsNothing);

    await tester.tap(find.byTooltip('Día anterior'));
    await tester.pumpAndSettle();

    expect(find.text('Ayer'), findsOneWidget);
    expect(find.text('Cena de anoche'), findsOneWidget);

    // El rótulo es el atajo de vuelta a hoy.
    await tester.tap(find.text('Ayer'));
    await tester.pumpAndSettle();

    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Cena de anoche'), findsNothing);
  });

  test('el resumen agrega calorías y macros', () {
    final day = DateTime(2026, 8, 5);
    final summary = DailySummary.fromEntries([
      MealEntry(
        id: '1',
        name: 'Pollo',
        type: MealType.lunch,
        calories: 200,
        date: day,
        protein: 30,
      ),
      MealEntry(
        id: '2',
        name: 'Arroz',
        type: MealType.lunch,
        calories: 150,
        date: day,
        carbs: 33,
      ),
    ]);

    expect(summary.calories, 350);
    expect(summary.protein, 30);
    expect(summary.carbs, 33);
  });
}
