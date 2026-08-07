import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Abre (y migra) la base de datos local de la app.
class AppDatabase {
  AppDatabase._();

  static const _fileName = 'nutricion.db';
  static const _version = 4;

  static Database? _instance;

  /// Devuelve la conexión compartida, abriéndola la primera vez.
  static Future<Database> instance() async {
    return _instance ??= await open();
  }

  /// Abre una conexión nueva. Pasar [path] permite usar bases efímeras
  /// (`inMemoryDatabasePath`) en los tests.
  static Future<Database> open({String? path}) async {
    final resolved = path ?? p.join(await getDatabasesPath(), _fileName);
    return openDatabase(
      resolved,
      version: _version,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _createSchema,
      onUpgrade: _upgradeSchema,
    );
  }

  static Future<void> _createSchema(Database db, int version) async {
    await _createMealEntries(db);
    await _createProfile(db);
    await _addCustomGoals(db);
    await _createDailyTrackers(db);
  }

  /// Migraciones acumulativas: cada salto de versión se aplica en orden, así
  /// que una base vieja llega al esquema actual pasando por todos.
  static Future<void> _upgradeSchema(Database db, int from, int to) async {
    if (from < 2) await _createProfile(db);
    // La 2 creaba el perfil ya sin objetivos propios; la 3 los añade a la
    // tabla que exista, sea recién creada arriba o venida de una base vieja.
    if (from < 3) await _addCustomGoals(db);
    if (from < 4) await _createDailyTrackers(db);
  }

  static Future<void> _createMealEntries(Database db) async {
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
    // El diario siempre se consulta por día, así que ese es el índice útil.
    await db.execute('CREATE INDEX idx_meal_entries_day ON meal_entries (day)');
  }

  /// Perfil del usuario. Es una tabla de una sola fila (`id = 1`): la app es
  /// de un único usuario, y fijar la clave hace que guardar sea siempre un
  /// reemplazo, sin tener que distinguir el alta de la modificación.
  static Future<void> _createProfile(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        weight_kg REAL NOT NULL,
        height_cm REAL NOT NULL,
        goal TEXT NOT NULL
      )
    ''');
  }

  /// Objetivos que el usuario fija a mano. Van en columnas aparte y anulables
  /// porque conviven con las medidas: cambiar de modo no borra ni unas ni
  /// otras, solo decide cuáles mandan.
  ///
  /// Cada columna se añade solo si falta. Hace falta porque esta migración se
  /// alcanza por dos caminos —una base recién creada, que ya viene con las
  /// columnas, y una vieja que hay que poner al día— y `ADD COLUMN` sobre una
  /// columna que ya existe no es un aviso: es un error que aborta la apertura
  /// de la base y deja la app sin arrancar.
  static Future<void> _addCustomGoals(Database db) async {
    await _addColumnIfMissing(
      db,
      table: 'profile',
      column: 'goal_mode',
      definition: "TEXT NOT NULL DEFAULT 'calculated'",
    );
    await _addColumnIfMissing(
      db,
      table: 'profile',
      column: 'custom_calories',
      definition: 'INTEGER',
    );
    await _addColumnIfMissing(
      db,
      table: 'profile',
      column: 'custom_protein',
      definition: 'REAL',
    );
    await _addColumnIfMissing(
      db,
      table: 'profile',
      column: 'custom_carbs',
      definition: 'REAL',
    );
    await _addColumnIfMissing(
      db,
      table: 'profile',
      column: 'custom_fat',
      definition: 'REAL',
    );
  }

  /// Añade una columna solo si la tabla no la tiene ya, dejando la migración
  /// repetible sin romperse.
  static Future<void> _addColumnIfMissing(
    Database db, {
    required String table,
    required String column,
    required String definition,
  }) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((row) => row['name'] == column);
    if (exists) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }

  /// Marcadores por día (agua y ejercicio). El día es la clave primaria: solo
  /// hay una fila por jornada, así que guardar es siempre un reemplazo.
  static Future<void> _createDailyTrackers(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_trackers (
        day TEXT PRIMARY KEY,
        water INTEGER NOT NULL DEFAULT 0,
        exercise INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }
}
