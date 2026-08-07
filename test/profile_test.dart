import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/core/database/app_database.dart';
import 'package:nutricion/src/core/theme/app_theme.dart';
import 'package:nutricion/src/features/backup/data/backup_repository.dart';
import 'package:nutricion/src/features/backup/data/backup_service.dart';
import 'package:nutricion/src/features/diary/data/diary_repository.dart';
import 'package:nutricion/src/features/diary/presentation/controllers/diary_controller.dart';
import 'package:nutricion/src/features/profile/data/profile_repository.dart';
import 'package:nutricion/src/features/profile/data/sqlite_profile_repository.dart';
import 'package:nutricion/src/features/profile/domain/profile.dart';
import 'package:nutricion/src/features/profile/presentation/screens/profile_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  Widget wrap(
    ProfileRepository repository, {
    VoidCallback? onChanged,
    BackupService? service,
  }) {
    return MaterialApp(
      theme: AppTheme.dark(),
      home: ProfileScreen(
        repository: repository,
        backupService: service,
        onChanged: onChanged,
      ),
    );
  }

  group('objetivo de calorías', () {
    test('perder recorta y ganar amplía sobre mantener', () {
      const base = Profile(weightKg: 70, heightCm: 175);

      final maintain = base.calorieGoal;
      final lose = base.copyWith(goal: NutritionGoal.lose).calorieGoal;
      final gain = base.copyWith(goal: NutritionGoal.gain).calorieGoal;

      expect(lose, lessThan(maintain));
      expect(gain, greaterThan(maintain));
    });

    test('sube con el peso y con la altura', () {
      const base = Profile(weightKg: 70, heightCm: 175);

      expect(
        base.copyWith(weightKg: 85).calorieGoal,
        greaterThan(base.calorieGoal),
      );
      expect(
        base.copyWith(heightCm: 190).calorieGoal,
        greaterThan(base.calorieGoal),
      );
    });

    test('el IMC sale de las dos medidas', () {
      const profile = Profile(weightKg: 70, heightCm: 175);

      // 70 / 1,75² = 22,86 → peso saludable.
      expect(profile.bmi, closeTo(22.86, 0.01));
      expect(profile.bmiLabel, 'Peso saludable');
    });
  });

  group('objetivos propios', () {
    test('en manual manda la cifra del usuario, no la calculada', () {
      const calculated = Profile(weightKg: 70, heightCm: 175);
      final custom = calculated.copyWith(
        goalMode: GoalMode.manual,
        customCalories: 2500,
      );

      expect(custom.calorieGoal, 2500);
      expect(custom.calorieGoal, isNot(calculated.calorieGoal));
    });

    test(
      'en calculado los objetivos propios quedan guardados pero no rigen',
      () {
        const base = Profile(weightKg: 70, heightCm: 175);
        final custom = base.copyWith(
          goalMode: GoalMode.manual,
          customCalories: 2500,
          customProtein: 200,
        );

        final back = custom.copyWith(goalMode: GoalMode.calculated);

        expect(back.calorieGoal, base.calorieGoal);
        expect(back.proteinGoal, base.proteinGoal);
        // Y siguen ahí para cuando se vuelva a manual.
        expect(back.customCalories, 2500);
        expect(back.customProtein, 200);
      },
    );

    test('cambiar el peso no mueve un objetivo puesto a mano', () {
      const profile = Profile(
        weightKg: 70,
        heightCm: 175,
        goalMode: GoalMode.manual,
        customCalories: 2500,
      );

      expect(profile.copyWith(weightKg: 95).calorieGoal, 2500);
    });

    test('un macro sin fijar se reparte desde las calorías propias', () {
      const profile = Profile(
        goalMode: GoalMode.manual,
        customCalories: 2000,
        customProtein: 180,
      );

      expect(profile.proteinGoal, 180);
      // 40 % de 2000 kcal a 4 kcal/g.
      expect(profile.carbsGoal, closeTo(200, 0.01));
      expect(profile.fatGoal, closeTo(2000 * 0.30 / 9, 0.01));
    });

    test('las calorías de los macros propios se suman con Atwater', () {
      const profile = Profile(
        goalMode: GoalMode.manual,
        customCalories: 2000,
        customProtein: 150,
        customCarbs: 200,
        customFat: 60,
      );

      // 150·4 + 200·4 + 60·9 = 1940.
      expect(profile.customMacroCalories, 1940);
    });

    test('el diario toma los macros propios del perfil', () async {
      final profileRepository = InMemoryProfileRepository(
        seed: const Profile(
          goalMode: GoalMode.manual,
          customCalories: 2200,
          customProtein: 190,
          customCarbs: 210,
          customFat: 70,
        ),
      );
      final controller = DiaryController(
        repository: InMemoryDiaryRepository(),
        profileRepository: profileRepository,
      );

      await controller.load();

      expect(controller.calorieGoal, 2200);
      expect(controller.macroGoals.protein, 190);
      expect(controller.macroGoals.carbs, 210);
      expect(controller.macroGoals.fat, 70);
    });
  });

  group('pantalla de perfil', () {
    // La sección de copia de seguridad va contra una base de verdad, aunque
    // los tests de aquí no lleguen a exportar ni a restaurar.
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    testWidgets('muestra el peso, la altura y el objetivo guardados', (
      tester,
    ) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(
          weightKg: 82,
          heightCm: 178,
          goal: NutritionGoal.lose,
        ),
      );

      await tester.pumpWidget(wrap(repository));
      await tester.pumpAndSettle();

      expect(find.text('82 kg', findRichText: true), findsOneWidget);
      expect(find.text('178 cm', findRichText: true), findsOneWidget);
      expect(find.text('Perder peso'), findsOneWidget);
    });

    testWidgets('cambiar el peso lo guarda y actualiza el objetivo', (
      tester,
    ) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(weightKg: 70, heightCm: 175),
      );
      var changed = false;

      await tester.pumpWidget(
        wrap(repository, onChanged: () => changed = true),
      );
      await tester.pumpAndSettle();

      final before = (await repository.load()).calorieGoal;

      await tester.tap(find.text('Peso'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '90');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('90 kg', findRichText: true), findsOneWidget);
      final saved = await repository.load();
      expect(saved.weightKg, 90);
      expect(saved.calorieGoal, greaterThan(before));
      expect(changed, isTrue);
    });

    testWidgets('cambiar la altura la guarda', (tester) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(weightKg: 70, heightCm: 175),
      );

      await tester.pumpWidget(wrap(repository));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Altura'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '182');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect((await repository.load()).heightCm, 182);
    });

    testWidgets('una medida fuera de rango no se guarda', (tester) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(weightKg: 70, heightCm: 175),
      );

      await tester.pumpWidget(wrap(repository));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Peso'));
      await tester.pumpAndSettle();
      // Un cero de más al teclear: el diálogo se queda abierto con el aviso.
      await tester.enterText(find.byType(TextFormField), '700');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Entre 25 y 300'), findsOneWidget);
      expect((await repository.load()).weightKg, 70);
    });

    testWidgets('pasar a manual parte de las cifras calculadas', (
      tester,
    ) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(weightKg: 70, heightCm: 175),
      );
      final calculated = (await repository.load()).calorieGoal;

      await tester.pumpWidget(wrap(repository));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Manual'));
      await tester.pumpAndSettle();

      final saved = await repository.load();
      expect(saved.goalMode, GoalMode.manual);
      expect(saved.customCalories, calculated);
      expect(saved.customProtein, closeTo(calculated * 0.30 / 4, 0.01));
      // Los tres macros pasan a ser editables.
      expect(find.text('Proteínas'), findsOneWidget);
      expect(find.text('Carbohidratos'), findsOneWidget);
      expect(find.text('Grasas'), findsOneWidget);
      // Y el objetivo por medidas deja de pintarse: no interviene.
      expect(find.text('Perder peso'), findsNothing);
    });

    testWidgets('en manual se teclean las calorías y cada macro', (
      tester,
    ) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(
          goalMode: GoalMode.manual,
          customCalories: 2000,
          customProtein: 150,
          customCarbs: 200,
          customFat: 67,
        ),
      );

      await tester.pumpWidget(wrap(repository));
      await tester.pumpAndSettle();

      await tester.tap(find.text('2000 kcal', findRichText: true));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '2600');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Proteínas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Proteínas'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '210');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      final saved = await repository.load();
      expect(saved.customCalories, 2600);
      expect(saved.customProtein, 210);
      // Los que no se han tocado siguen como estaban.
      expect(saved.customCarbs, 200);
      expect(saved.customFat, 67);
      expect(find.text('2600 kcal', findRichText: true), findsOneWidget);
      expect(find.text('210 g', findRichText: true), findsOneWidget);
    });

    testWidgets('avisa cuando los macros no cuadran con las calorías', (
      tester,
    ) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(
          goalMode: GoalMode.manual,
          customCalories: 2000,
          customProtein: 50,
          customCarbs: 50,
          customFat: 20,
        ),
      );

      await tester.pumpWidget(wrap(repository));
      await tester.pumpAndSettle();

      // 50·4 + 50·4 + 20·9 = 580 kcal frente a las 2000 fijadas.
      expect(find.textContaining('Tus macros suman 580 kcal'), findsOneWidget);
    });

    testWidgets('volver a calculado devuelve el mando a las medidas', (
      tester,
    ) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(
          weightKg: 70,
          heightCm: 175,
          goalMode: GoalMode.manual,
          customCalories: 2600,
        ),
      );

      await tester.pumpWidget(wrap(repository));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Calculado'));
      await tester.pumpAndSettle();

      final saved = await repository.load();
      expect(saved.goalMode, GoalMode.calculated);
      expect(saved.calorieGoal, saved.calculatedCalorieGoal);
      // Lo tecleado se conserva por si se vuelve a manual.
      expect(saved.customCalories, 2600);
      expect(find.text('Mantener peso'), findsOneWidget);
    });

    testWidgets('elegir otro objetivo lo guarda', (tester) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(goal: NutritionGoal.maintain),
      );

      await tester.pumpWidget(wrap(repository));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ganar masa'));
      await tester.pumpAndSettle();

      expect((await repository.load()).goal, NutritionGoal.gain);
    });

    testWidgets('la copia de seguridad cuelga del final de la pantalla', (
      tester,
    ) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(weightKg: 70, heightCm: 175),
      );
      final db = await AppDatabase.open(path: inMemoryDatabasePath);
      addTearDown(db.close);

      await tester.pumpWidget(
        wrap(
          repository,
          service: BackupService(
            repository: SqliteBackupRepository(database: db),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Está debajo del objetivo, así que hay que bajar hasta ella.
      await tester.scrollUntilVisible(
        find.text('Copia de seguridad'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('Guardar una copia'), findsOneWidget);
      expect(find.text('Restaurar una copia'), findsOneWidget);
    });

    testWidgets('sin servicio de copia no se enseña esa sección', (
      tester,
    ) async {
      final repository = InMemoryProfileRepository(
        seed: const Profile(weightKg: 70, heightCm: 175),
      );

      await tester.pumpWidget(wrap(repository));
      await tester.pumpAndSettle();

      expect(find.text('Copia de seguridad'), findsNothing);
    });
  });

  group('el diario toma su objetivo del perfil', () {
    test('usa la cifra que sale del perfil guardado', () async {
      final profileRepository = InMemoryProfileRepository(
        seed: const Profile(
          weightKg: 90,
          heightCm: 185,
          goal: NutritionGoal.gain,
        ),
      );
      final controller = DiaryController(
        repository: InMemoryDiaryRepository(),
        profileRepository: profileRepository,
      );

      await controller.load();

      expect(
        controller.calorieGoal,
        (await profileRepository.load()).calorieGoal,
      );
    });

    test('recargar recoge el objetivo cambiado entretanto', () async {
      final profileRepository = InMemoryProfileRepository(
        seed: const Profile(weightKg: 70, heightCm: 175),
      );
      final controller = DiaryController(
        repository: InMemoryDiaryRepository(),
        profileRepository: profileRepository,
      );
      await controller.load();
      final before = controller.calorieGoal;

      await profileRepository.save(
        const Profile(weightKg: 70, heightCm: 175, goal: NutritionGoal.lose),
      );
      await controller.load();

      expect(controller.calorieGoal, lessThan(before));
    });

    test('sin perfil se queda con el objetivo de partida', () async {
      final controller = DiaryController(repository: InMemoryDiaryRepository());

      await controller.load();

      expect(controller.calorieGoal, Profile.initial.calorieGoal);
    });
  });

  group('perfil en la base de datos', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    test('sin perfil guardado devuelve el de partida', () async {
      final repository = SqliteProfileRepository(
        database: await AppDatabase.open(path: inMemoryDatabasePath),
      );

      expect((await repository.load()).weightKg, Profile.initial.weightKg);
    });

    test('una base de la versión 1 se migra sin perder el diario', () async {
      final path = '${Directory.systemTemp.path}/nutricion_test_migracion.db';
      await databaseFactory.deleteDatabase(path);

      // Base tal y como la dejaba la versión 1: con diario y sin perfil.
      final old = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE meal_entries (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                type TEXT NOT NULL,
                calories INTEGER NOT NULL,
                day TEXT NOT NULL,
                protein REAL NOT NULL DEFAULT 0,
                carbs REAL NOT NULL DEFAULT 0,
                fat REAL NOT NULL DEFAULT 0
              )
            ''');
          },
        ),
      );
      await old.insert('meal_entries', {
        'id': '1',
        'name': 'Avena',
        'type': 'breakfast',
        'calories': 350,
        'day': '2026-08-05',
        'protein': 12.0,
        'carbs': 60.0,
        'fat': 7.0,
      });
      await old.close();

      // Al abrirla la versión nueva aparece el perfil y el diario sigue ahí.
      final db = await AppDatabase.open(path: path);
      final repository = SqliteProfileRepository(database: db);
      await repository.save(const Profile(weightKg: 77, heightCm: 180));

      expect((await repository.load()).weightKg, 77);
      expect(await db.query('meal_entries'), hasLength(1));
      await databaseFactory.deleteDatabase(path);
    });

    test('los objetivos propios sobreviven al guardado', () async {
      final repository = SqliteProfileRepository(
        database: await AppDatabase.open(path: inMemoryDatabasePath),
      );

      await repository.save(
        const Profile(
          goalMode: GoalMode.manual,
          customCalories: 2450,
          customProtein: 185.5,
          customCarbs: 240,
          customFat: 75,
        ),
      );

      final saved = await repository.load();
      expect(saved.goalMode, GoalMode.manual);
      expect(saved.customCalories, 2450);
      expect(saved.customProtein, 185.5);
      expect(saved.calorieGoal, 2450);
    });

    test('una base de la versión 2 gana los objetivos propios', () async {
      final path = '${Directory.systemTemp.path}/nutricion_test_v2.db';
      await databaseFactory.deleteDatabase(path);

      // Base tal y como la dejaba la versión 2: perfil sin objetivos propios.
      final old = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE profile (
                id INTEGER PRIMARY KEY CHECK (id = 1),
                weight_kg REAL NOT NULL,
                height_cm REAL NOT NULL,
                goal TEXT NOT NULL
              )
            ''');
            await db.insert('profile', {
              'id': 1,
              'weight_kg': 77.0,
              'height_cm': 180.0,
              'goal': 'lose',
            });
          },
        ),
      );
      await old.close();

      final db = await AppDatabase.open(path: path);
      final repository = SqliteProfileRepository(database: db);

      // El perfil de antes se lee igual y sigue en modo calculado.
      final migrated = await repository.load();
      expect(migrated.weightKg, 77);
      expect(migrated.goal, NutritionGoal.lose);
      expect(migrated.goalMode, GoalMode.calculated);
      expect(migrated.customCalories, isNull);

      // Y ya admite objetivos propios.
      await repository.save(
        migrated.copyWith(goalMode: GoalMode.manual, customCalories: 2300),
      );
      expect((await repository.load()).calorieGoal, 2300);
      await databaseFactory.deleteDatabase(path);
    });

    test('guardar dos veces deja una sola fila, la última', () async {
      final db = await AppDatabase.open(path: inMemoryDatabasePath);
      final repository = SqliteProfileRepository(database: db);

      await repository.save(const Profile(weightKg: 80, heightCm: 180));
      await repository.save(
        const Profile(weightKg: 78, heightCm: 180, goal: NutritionGoal.lose),
      );

      final rows = await db.query('profile');
      expect(rows, hasLength(1));
      final saved = await repository.load();
      expect(saved.weightKg, 78);
      expect(saved.goal, NutritionGoal.lose);
    });
  });
}
