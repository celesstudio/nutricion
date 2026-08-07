import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/daily_tracker.dart';
import '../domain/meal_entry.dart';
import 'diary_repository.dart';

/// Diario respaldado por la base de datos local.
class SqliteDiaryRepository implements DiaryRepository {
  SqliteDiaryRepository({Database? database}) : _database = database;

  static const _table = 'meal_entries';
  static const _trackersTable = 'daily_trackers';

  Database? _database;

  Future<Database> get _db async => _database ??= await AppDatabase.instance();

  @override
  Future<List<MealEntry>> entriesFor(DateTime day) async {
    final db = await _db;
    final rows = await db.query(
      _table,
      where: 'day = ?',
      whereArgs: [MealEntry.dayKey(day)],
      orderBy: 'rowid',
    );
    return rows.map(MealEntry.fromRow).toList();
  }

  @override
  Future<List<MealEntry>> entriesBetween(DateTime from, DateTime to) async {
    final db = await _db;
    // Las claves de día son `YYYY-MM-DD`, así que el orden de texto coincide
    // con el cronológico y BETWEEN aprovecha el índice por día.
    final rows = await db.query(
      _table,
      where: 'day BETWEEN ? AND ?',
      whereArgs: [MealEntry.dayKey(from), MealEntry.dayKey(to)],
      orderBy: 'day, rowid',
    );
    return rows.map(MealEntry.fromRow).toList();
  }

  @override
  Future<void> add(MealEntry entry) async {
    final db = await _db;
    await db.insert(
      _table,
      entry.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> remove(String id) async {
    final db = await _db;
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<DailyTracker> trackerFor(DateTime day) async {
    final db = await _db;
    final rows = await db.query(
      _trackersTable,
      where: 'day = ?',
      whereArgs: [MealEntry.dayKey(day)],
      limit: 1,
    );
    if (rows.isEmpty) return const DailyTracker();
    return DailyTracker.fromRow(rows.first);
  }

  @override
  Future<Map<String, DailyTracker>> trackersBetween(
    DateTime from,
    DateTime to,
  ) async {
    final db = await _db;
    final rows = await db.query(
      _trackersTable,
      where: 'day BETWEEN ? AND ?',
      whereArgs: [MealEntry.dayKey(from), MealEntry.dayKey(to)],
    );
    return {
      for (final row in rows) row['day'] as String: DailyTracker.fromRow(row),
    };
  }

  @override
  Future<void> saveTracker(DateTime day, DailyTracker tracker) async {
    final db = await _db;
    await db.insert(
      _trackersTable,
      tracker.toRow(MealEntry.dayKey(day)),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
