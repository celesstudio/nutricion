import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/features/diary/domain/daily_summary.dart';
import 'package:nutricion/src/features/diary/domain/history_stats.dart';
import 'package:nutricion/src/features/diary/domain/meal_entry.dart';
import 'package:nutricion/src/features/diary/presentation/widgets/macro_chart.dart';

DayRecord record(
  DateTime day, {
  double protein = 0,
  double carbs = 0,
  double fat = 0,
}) {
  final entry = MealEntry(
    id: '${day.day}',
    name: 'Alimento',
    type: MealType.lunch,
    calories: 100,
    date: day,
    protein: protein,
    carbs: carbs,
    fat: fat,
  );
  return DayRecord(
    day: day,
    summary: DailySummary.fromEntries([entry]),
    entries: [entry],
  );
}

Future<void> pump(WidgetTester tester, List<DayRecord> days) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: MacroChart(days: days)),
      ),
    ),
  );
}

void main() {
  group('MacroChart', () {
    testWidgets('pinta tres barras por día', (tester) async {
      final days = [
        record(DateTime(2026, 8, 6), protein: 40, carbs: 120, fat: 30),
        record(DateTime(2026, 8, 5), protein: 60, carbs: 90, fat: 50),
      ];

      await pump(tester, days);
      await tester.pumpAndSettle();

      // Una barra llena por macro y día, más su pista de fondo.
      expect(find.byType(FractionallySizedBox), findsNWidgets(3 * days.length));
    });

    testWidgets('los tres macros comparten escala', (tester) async {
      // El máximo del periodo son los 120 g de carbohidratos: la proteína de
      // 60 g tiene que salir a la mitad de alto, no a tope por ser el mayor
      // de su propia fila.
      final days = [
        record(DateTime(2026, 8, 6), protein: 60, carbs: 120, fat: 0),
      ];

      await pump(tester, days);
      await tester.pumpAndSettle();

      final bars = tester
          .widgetList<FractionallySizedBox>(find.byType(FractionallySizedBox))
          .toList();
      expect(bars[0].heightFactor, closeTo(0.5, 0.001));
      expect(bars[1].heightFactor, closeTo(1.0, 0.001));
      // Un macro a cero deja un resto visible para que el día no parezca un
      // hueco en la serie.
      expect(bars[2].heightFactor, closeTo(0.02, 0.001));
    });

    testWidgets('nombra los tres macros en la leyenda', (tester) async {
      await pump(tester, [
        record(DateTime(2026, 8, 6), protein: 40, carbs: 120, fat: 30),
      ]);
      await tester.pumpAndSettle();

      // Abreviados: enteros no caben los tres en una fila y la leyenda se
      // partiría en dos líneas, que es alto que la tarjeta no tiene.
      expect(find.text('Prot.'), findsOneWidget);
      expect(find.text('Carbs.'), findsOneWidget);
      expect(find.text('Grasas'), findsOneWidget);
    });

    testWidgets('un periodo sin macros no revienta la escala', (tester) async {
      // Todo a cero: dividir por el máximo sería dividir por cero.
      await pump(tester, [record(DateTime(2026, 8, 6))]);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final bars = tester.widgetList<FractionallySizedBox>(
        find.byType(FractionallySizedBox),
      );
      for (final bar in bars) {
        expect(bar.heightFactor, closeTo(0.02, 0.001));
      }
    });

    testWidgets('cabe en un móvil estrecho con el texto grande', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final days = [
        for (var i = 55; i >= 0; i--)
          record(
            DateTime(2026, 8, 6).subtract(Duration(days: i)),
            protein: 40,
            carbs: 120,
            fat: 30,
          ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: Scaffold(
              body: SingleChildScrollView(child: MacroChart(days: days)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
