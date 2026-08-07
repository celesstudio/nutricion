import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/profile.dart';
import 'profile_repository.dart';

/// Perfil respaldado por la base de datos local.
class SqliteProfileRepository implements ProfileRepository {
  SqliteProfileRepository({Database? database}) : _database = database;

  static const _table = 'profile';

  /// La tabla guarda una sola fila, siempre con esta clave.
  static const _rowId = 1;

  Database? _database;

  Future<Database> get _db async => _database ??= await AppDatabase.instance();

  @override
  Future<Profile> load() async {
    final db = await _db;
    final rows = await db.query(_table, where: 'id = ?', whereArgs: [_rowId]);
    return rows.isEmpty ? Profile.initial : Profile.fromRow(rows.first);
  }

  @override
  Future<void> save(Profile profile) async {
    final db = await _db;
    await db.insert(_table, {
      'id': _rowId,
      ...profile.toRow(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
