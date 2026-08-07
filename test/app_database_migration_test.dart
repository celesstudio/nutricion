import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutricion/src/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Migraciones sobre bases ya existentes.
///
/// Estas pruebas nacen de un fallo real: al abrir la app sobre una base que ya
/// traía las columnas de objetivos, la migración volvía a añadirlas, SQLite
/// abortaba con «duplicate column name: goal_mode» y la app se quedaba con el
/// indicador girando para siempre.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  /// Crea una base con el esquema de la versión 2: perfil ya creado, pero
  /// todavía sin las columnas de objetivos propios ni los marcadores diarios.
  Future<void> createV2Database(String path) async {
    final db = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(version: 2),
    );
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
    await db.execute('CREATE INDEX idx_meal_entries_day ON meal_entries (day)');
    await db.execute('''
      CREATE TABLE profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        weight_kg REAL NOT NULL,
        height_cm REAL NOT NULL,
        goal TEXT NOT NULL
      )
    ''');
    await db.close();
  }

  /// Una base con el perfil ya completo pero declarada en una versión vieja:
  /// es la forma que tenía la base que rompía la app, y obliga a la migración
  /// a pasar por encima de columnas que ya existen.
  Future<void> createProfileWithGoalsAtVersion2(String path) async {
    final db = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(version: 2),
    );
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
    await db.execute('''
      CREATE TABLE profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        weight_kg REAL NOT NULL,
        height_cm REAL NOT NULL,
        goal TEXT NOT NULL,
        goal_mode TEXT NOT NULL DEFAULT 'calculated',
        custom_calories INTEGER,
        custom_protein REAL,
        custom_carbs REAL,
        custom_fat REAL
      )
    ''');
    await db.close();
  }

  Future<String> freshPath(String name) async {
    final path = '${Directory.systemTemp.path}/nutricion_migration_$name.db';
    await databaseFactory.deleteDatabase(path);
    return path;
  }

  test('una base de la versión 2 se pone al día sin romperse', () async {
    final path = await freshPath('v2');
    await createV2Database(path);

    final db = await AppDatabase.open(path: path);

    expect(await db.getVersion(), 4);
    // Las columnas y tablas que añaden las versiones 3 y 4 tienen que estar.
    final columns = await db.rawQuery('PRAGMA table_info(profile)');
    expect(
      columns.map((row) => row['name']),
      containsAll(['goal_mode', 'custom_calories', 'custom_fat']),
    );
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    expect(tables.map((row) => row['name']), contains('daily_trackers'));

    await db.close();
    await databaseFactory.deleteDatabase(path);
  });

  test('migrar no falla si las columnas ya estaban', () async {
    // El fallo exacto que dejaba la app sin arrancar: «duplicate column name:
    // goal_mode». La migración tiene que ser repetible.
    final path = await freshPath('duplicated');
    await createProfileWithGoalsAtVersion2(path);

    final db = await AppDatabase.open(path: path);

    expect(await db.getVersion(), 4);
    await db.close();
    await databaseFactory.deleteDatabase(path);
  });

  test('los datos de una base vieja sobreviven a la migración', () async {
    final path = await freshPath('data');
    await createV2Database(path);

    final seed = await databaseFactory.openDatabase(path);
    await seed.insert('meal_entries', {
      'id': '1',
      'name': 'Arroz con pollo',
      'type': 'lunch',
      'calories': 520,
      'day': '2026-08-05',
      'protein': 30.0,
      'carbs': 60.0,
      'fat': 12.0,
    });
    await seed.close();

    final db = await AppDatabase.open(path: path);
    final rows = await db.query('meal_entries');

    expect(rows.single['name'], 'Arroz con pollo');
    expect(rows.single['calories'], 520);

    await db.close();
    await databaseFactory.deleteDatabase(path);
  });

  test('abrir dos veces seguidas no vuelve a migrar', () async {
    final path = await freshPath('reopen');
    await createV2Database(path);

    final first = await AppDatabase.open(path: path);
    await first.close();
    // La segunda apertura ya encuentra la versión al día y no migra; si lo
    // hiciera, volvería a chocar con las columnas existentes.
    final second = await AppDatabase.open(path: path);

    expect(await second.getVersion(), 4);
    await second.close();
    await databaseFactory.deleteDatabase(path);
  });
}
