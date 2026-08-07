import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../diary/domain/daily_tracker.dart';
import '../../diary/domain/meal_entry.dart';
import '../../profile/domain/profile.dart';
import '../domain/backup_data.dart';

/// Lee y escribe la base de datos entera de una vez.
///
/// Va por libre de [DiaryRepository] y [ProfileRepository] a propósito: esos
/// dos trabajan por día y por registro, que es lo que necesitan las pantallas,
/// mientras que aquí hace falta justo lo contrario —todo el contenido de un
/// tirón, y en el caso de restaurar, reemplazado dentro de una transacción.
abstract class BackupRepository {
  /// Vuelca todo lo registrado.
  Future<BackupData> export();

  /// Reemplaza el contenido de la base por el de [data].
  Future<void> restore(BackupData data);
}

class SqliteBackupRepository implements BackupRepository {
  SqliteBackupRepository({Database? database}) : _database = database;

  Database? _database;

  Future<Database> get _db async => _database ??= await AppDatabase.instance();

  @override
  Future<BackupData> export() async {
    final db = await _db;
    final profileRows = await db.query('profile', where: 'id = 1');
    final entryRows = await db.query('meal_entries', orderBy: 'day, rowid');
    final trackerRows = await db.query('daily_trackers', orderBy: 'day');

    return BackupData(
      profile: profileRows.isEmpty
          ? Profile.initial
          : Profile.fromRow(profileRows.first),
      entries: entryRows.map(MealEntry.fromRow).toList(),
      trackers: {
        for (final row in trackerRows)
          row['day']! as String: DailyTracker.fromRow(row),
      },
      exportedAt: DateTime.now(),
    );
  }

  /// Restaurar reemplaza, no fusiona: mezclar dos historiales daría días con
  /// las comidas duplicadas y sin forma de saber cuál sobra. El usuario ya ha
  /// confirmado en la pantalla que pierde lo que tenga sin guardar.
  ///
  /// Todo va en una transacción para que un fichero que falle a media lectura
  /// no deje la base con el diario borrado y sin restaurar.
  @override
  Future<void> restore(BackupData data) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('meal_entries');
      await txn.delete('daily_trackers');
      await txn.delete('profile');

      final batch = txn.batch();
      batch.insert('profile', {'id': 1, ...data.profile.toRow()});
      for (final entry in data.entries) {
        batch.insert(
          'meal_entries',
          entry.toRow(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final tracker in data.trackers.entries) {
        batch.insert(
          'daily_trackers',
          tracker.value.toRow(tracker.key),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }
}
