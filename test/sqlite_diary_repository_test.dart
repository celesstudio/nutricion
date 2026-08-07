import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/core/database/app_database.dart';
import 'package:nutricion/src/features/diary/data/sqlite_diary_repository.dart';
import 'package:nutricion/src/features/diary/domain/daily_tracker.dart';
import 'package:nutricion/src/features/diary/domain/meal_entry.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late SqliteDiaryRepository repository;

  setUp(() async {
    // Base efímera por test: cada uno arranca con el esquema recién creado.
    final db = await AppDatabase.open(path: inMemoryDatabasePath);
    repository = SqliteDiaryRepository(database: db);
  });

  MealEntry entry(String id, {required DateTime date, int calories = 100}) {
    return MealEntry(
      id: id,
      name: 'Alimento $id',
      type: MealType.lunch,
      calories: calories,
      date: date,
      protein: 10,
      carbs: 20,
      fat: 5,
    );
  }

  test('guarda y recupera las entradas de un día', () async {
    final day = DateTime(2026, 8, 5);
    await repository.add(entry('1', date: day, calories: 250));

    final entries = await repository.entriesFor(day);

    expect(entries, hasLength(1));
    expect(entries.single.name, 'Alimento 1');
    expect(entries.single.calories, 250);
    expect(entries.single.protein, 10);
    expect(entries.single.type, MealType.lunch);
  });

  test('solo devuelve las entradas del día consultado', () async {
    await repository.add(entry('1', date: DateTime(2026, 8, 5)));
    await repository.add(entry('2', date: DateTime(2026, 8, 6)));

    final entries = await repository.entriesFor(DateTime(2026, 8, 5));

    expect(entries.map((e) => e.id), ['1']);
  });

  test('ignora la hora al agrupar por día', () async {
    await repository.add(entry('1', date: DateTime(2026, 8, 5, 21, 30)));

    final entries = await repository.entriesFor(DateTime(2026, 8, 5, 7));

    expect(entries, hasLength(1));
  });

  test('borra una entrada por id', () async {
    final day = DateTime(2026, 8, 5);
    await repository.add(entry('1', date: day));
    await repository.add(entry('2', date: day));

    await repository.remove('1');

    expect((await repository.entriesFor(day)).map((e) => e.id), ['2']);
  });

  test('guarda y recupera los marcadores del día', () async {
    final day = DateTime(2026, 8, 5);

    expect((await repository.trackerFor(day)).waterMl, 0);

    await repository.saveTracker(
      day,
      const DailyTracker(waterMl: 1750, exercise: 4),
    );
    final tracker = await repository.trackerFor(day);

    expect(tracker.waterMl, 1750);
    expect(tracker.exercise, 4);
    // Un día sin registrar sigue a cero: los marcadores no se arrastran.
    expect((await repository.trackerFor(DateTime(2026, 8, 6))).waterMl, 0);
  });

  test('guardar dos veces el mismo día reemplaza la fila', () async {
    final day = DateTime(2026, 8, 5);
    await repository.saveTracker(day, const DailyTracker(waterMl: 250));
    await repository.saveTracker(day, const DailyTracker(waterMl: 2500));

    expect((await repository.trackerFor(day)).waterMl, 2500);
  });

  test('los datos sobreviven a reabrir el repositorio', () async {
    final day = DateTime(2026, 8, 5);
    final path = '${Directory.systemTemp.path}/nutricion_test_persist.db';
    await databaseFactory.deleteDatabase(path);

    final first = SqliteDiaryRepository(
      database: await AppDatabase.open(path: path),
    );
    await first.add(entry('1', date: day, calories: 420));

    final second = SqliteDiaryRepository(
      database: await AppDatabase.open(path: path),
    );
    final entries = await second.entriesFor(day);

    expect(entries.single.calories, 420);
    await databaseFactory.deleteDatabase(path);
  });
}
