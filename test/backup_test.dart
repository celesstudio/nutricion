import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/core/database/app_database.dart';
import 'package:nutricion/src/features/backup/data/backup_repository.dart';
import 'package:nutricion/src/features/backup/domain/backup_data.dart';
import 'package:nutricion/src/features/diary/data/sqlite_diary_repository.dart';
import 'package:nutricion/src/features/diary/domain/daily_tracker.dart';
import 'package:nutricion/src/features/diary/domain/meal_entry.dart';
import 'package:nutricion/src/features/profile/data/sqlite_profile_repository.dart';
import 'package:nutricion/src/features/profile/domain/profile.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late SqliteBackupRepository backup;
  late SqliteDiaryRepository diary;
  late SqliteProfileRepository profiles;

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath);
    backup = SqliteBackupRepository(database: db);
    diary = SqliteDiaryRepository(database: db);
    profiles = SqliteProfileRepository(database: db);
  });

  tearDown(() => db.close());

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

  /// Deja la base con algo de todo: perfil, comidas de dos días y marcadores.
  Future<void> seed() async {
    await profiles.save(
      const Profile(
        weightKg: 82,
        heightCm: 178,
        goal: NutritionGoal.lose,
        goalMode: GoalMode.manual,
        customCalories: 2200,
        customProtein: 160,
        customCarbs: 220,
        customFat: 70,
      ),
    );
    await diary.add(entry('1', date: DateTime(2026, 8, 4), calories: 320));
    await diary.add(entry('2', date: DateTime(2026, 8, 5), calories: 540));
    await diary.saveTracker(
      DateTime(2026, 8, 4),
      const DailyTracker(waterMl: 1500, exercise: 3),
    );
  }

  group('exportar', () {
    test('recoge el perfil, las comidas y los marcadores', () async {
      await seed();

      final data = await backup.export();

      expect(data.entries, hasLength(2));
      expect(data.profile.weightKg, 82);
      expect(data.profile.customCalories, 2200);
      expect(data.trackers['2026-08-04']?.waterMl, 1500);
      expect(data.dayCount, 2);
    });

    test('una base vacía da una copia válida, no un error', () async {
      final data = await backup.export();

      expect(data.entries, isEmpty);
      expect(data.trackers, isEmpty);
      // Sin perfil guardado se exporta el de partida, que es lo que la app
      // enseña en ese caso.
      expect(data.profile.weightKg, Profile.initial.weightKg);
    });
  });

  group('ida y vuelta', () {
    test('restaurar sobre una base vacía devuelve todo tal cual', () async {
      await seed();
      final exported = await backup.export();

      // El viaje completo por el fichero: lo que se restaura ha pasado por
      // texto, que es donde se pierden los tipos si la serialización falla.
      final decoded = jsonDecode(jsonEncode(exported.toJson()));
      final data = BackupData.fromJson(decoded as Map<String, Object?>);

      final fresh = await AppDatabase.open(path: inMemoryDatabasePath);
      addTearDown(fresh.close);
      await SqliteBackupRepository(database: fresh).restore(data);

      final restoredDiary = SqliteDiaryRepository(database: fresh);
      final restoredProfile = await SqliteProfileRepository(
        database: fresh,
      ).load();

      final day5 = await restoredDiary.entriesFor(DateTime(2026, 8, 5));
      expect(day5.single.calories, 540);
      expect(day5.single.type, MealType.lunch);
      expect(day5.single.protein, 10);

      final tracker = await restoredDiary.trackerFor(DateTime(2026, 8, 4));
      expect(tracker.waterMl, 1500);
      expect(tracker.exercise, 3);

      expect(restoredProfile.weightKg, 82);
      expect(restoredProfile.goal, NutritionGoal.lose);
      expect(restoredProfile.goalMode, GoalMode.manual);
      expect(restoredProfile.customProtein, 160);
    });

    test('restaurar reemplaza lo que hubiera, no lo suma', () async {
      await seed();
      final data = await backup.export();

      // Un día que no está en la copia: tras restaurar no debe quedar rastro.
      await diary.add(entry('3', date: DateTime(2026, 8, 9)));
      await backup.restore(data);

      expect(await diary.entriesFor(DateTime(2026, 8, 9)), isEmpty);
      expect(await diary.entriesFor(DateTime(2026, 8, 5)), hasLength(1));
      final all = await diary.entriesBetween(
        DateTime(2026, 1, 1),
        DateTime(2026, 12, 31),
      );
      expect(all, hasLength(2));
    });

    test('restaurar dos veces la misma copia deja lo mismo', () async {
      await seed();
      final data = await backup.export();

      await backup.restore(data);
      await backup.restore(data);

      final all = await diary.entriesBetween(
        DateTime(2026, 1, 1),
        DateTime(2026, 12, 31),
      );
      expect(all, hasLength(2));
    });
  });

  group('ficheros que no valen', () {
    test('rechaza un JSON que no es una copia de la app', () {
      expect(
        () => BackupData.fromJson(const {'hola': 'mundo'}),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('rechaza una copia de una versión más nueva', () async {
      await seed();
      final json = (await backup.export()).toJson();
      json['version'] = BackupData.formatVersion + 1;

      expect(
        () => BackupData.fromJson(json),
        throwsA(
          isA<BackupFormatException>().having(
            (e) => e.message,
            'mensaje',
            contains('Actualiza'),
          ),
        ),
      );
    });

    test('rechaza una copia a la que le faltan las comidas', () async {
      await seed();
      final json = (await backup.export()).toJson();
      json.remove('entries');

      expect(
        () => BackupData.fromJson(json),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('rechaza una comida con los campos cambiados', () async {
      await seed();
      final json = (await backup.export()).toJson();
      (json['entries']! as List).first = {'id': 'x', 'name': 'sin calorías'};

      expect(
        () => BackupData.fromJson(json),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('una copia sin fecha se lee igual', () async {
      await seed();
      final json = (await backup.export()).toJson();
      json.remove('exportedAt');

      final data = BackupData.fromJson(json);

      expect(data.exportedAt, isNull);
      expect(data.entries, hasLength(2));
    });
  });

  test('un fallo a media restauración no borra lo que había', () async {
    await seed();

    // Una comida con el tipo de dato cambiado: pasa la lectura del JSON pero
    // revienta al insertarse. Es el caso que justifica la transacción, porque
    // el borrado ya ha ocurrido cuando llega el fallo.
    final corrupted = BackupData(
      profile: Profile.initial,
      entries: [entry('1', date: DateTime(2026, 8, 4))],
      trackers: const {'no-es-un-día': DailyTracker(waterMl: -1)},
    );
    // Fuerza el fallo: `day` es la clave primaria y no admite nulo.
    await db.execute('CREATE TRIGGER fail_insert BEFORE INSERT ON meal_entries '
        "BEGIN SELECT RAISE(ABORT, 'fallo simulado'); END");

    await expectLater(backup.restore(corrupted), throwsA(isA<Object>()));

    await db.execute('DROP TRIGGER fail_insert');
    // Lo de antes sigue ahí: la transacción deshizo el borrado.
    final all = await diary.entriesBetween(
      DateTime(2026, 1, 1),
      DateTime(2026, 12, 31),
    );
    expect(all, hasLength(2));
    expect((await profiles.load()).weightKg, 82);
  });
}
