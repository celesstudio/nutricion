import '../../diary/domain/daily_tracker.dart';
import '../../diary/domain/meal_entry.dart';
import '../../profile/domain/profile.dart';

/// Un fichero de copia de seguridad mal formado. Lleva un mensaje ya escrito
/// para el usuario: quien restaura no sabe qué es un JSON, así que «el fichero
/// no es una copia de Nutrición» le sirve y «FormatException» no.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Todo lo que el usuario ha registrado, en memoria y listo para volcarse a un
/// fichero: el perfil, el diario entero y los marcadores de cada día.
///
/// Se serializa a JSON y no se copia el `.db` en crudo a propósito. El fichero
/// de SQLite depende de la versión del esquema, y una copia hecha hoy tendría
/// que restaurarse sobre una base idéntica; el JSON, en cambio, lo lee
/// [BackupData.fromJson], que sabe rellenar lo que falte. Así una copia
/// sobrevive a las migraciones que vengan después.
class BackupData {
  const BackupData({
    required this.profile,
    required this.entries,
    required this.trackers,
    this.exportedAt,
  });

  /// Versión del formato del fichero, no de la app ni del esquema de la base.
  /// Solo sube si el JSON cambia de forma y hay que distinguir al leerlo.
  static const int formatVersion = 1;

  /// Marca que identifica el fichero como una copia de esta app. Sin esto, un
  /// JSON cualquiera con las claves por casualidad correctas se restauraría.
  static const String _magic = 'nutricion-backup';

  final Profile profile;
  final List<MealEntry> entries;

  /// Marcadores por clave de día (`YYYY-MM-DD`), como los devuelve el
  /// repositorio.
  final Map<String, DailyTracker> trackers;

  /// Cuándo se generó la copia. Se muestra al restaurar para que el usuario
  /// confirme que es el fichero que cree.
  final DateTime? exportedAt;

  Map<String, Object?> toJson() => {
    'format': _magic,
    'version': formatVersion,
    'exportedAt': (exportedAt ?? DateTime.now()).toIso8601String(),
    'profile': profile.toRow(),
    'entries': [for (final entry in entries) entry.toRow()],
    'trackers': [
      for (final entry in trackers.entries) entry.value.toRow(entry.key),
    ],
  };

  /// Reconstruye una copia desde el JSON ya decodificado.
  ///
  /// Cualquier cosa que no cuadre para en un [BackupFormatException]: el
  /// fichero lo elige el usuario del explorador de archivos, así que llegar
  /// aquí con un PDF o con una copia a medio escribir es un caso normal, no un
  /// fallo de programación.
  factory BackupData.fromJson(Map<String, Object?> json) {
    if (json['format'] != _magic) {
      throw const BackupFormatException(
        'El fichero no es una copia de seguridad de Nutrición.',
      );
    }
    final version = json['version'];
    if (version is! int || version > formatVersion) {
      throw const BackupFormatException(
        'La copia se hizo con una versión más nueva de la app. '
        'Actualiza Nutrición para restaurarla.',
      );
    }

    try {
      return BackupData(
        profile: Profile.fromRow(_map(json['profile'], 'perfil')),
        entries: [
          for (final row in _list(json['entries'], 'comidas'))
            MealEntry.fromRow(_map(row, 'comidas')),
        ],
        trackers: {
          for (final row in _list(json['trackers'], 'marcadores'))
            _map(row, 'marcadores')['day']! as String: DailyTracker.fromRow(
              _map(row, 'marcadores'),
            ),
        },
        exportedAt: DateTime.tryParse(json['exportedAt'] as String? ?? ''),
      );
    } on BackupFormatException {
      rethrow;
    } on Object {
      // `fromRow` de cada modelo revienta con lo que sea que falte o venga con
      // el tipo cambiado. El detalle no le dice nada al usuario; lo que
      // importa es que el fichero no sirve y que sus datos siguen intactos.
      throw const BackupFormatException(
        'La copia de seguridad está dañada o incompleta.',
      );
    }
  }

  static Map<String, Object?> _map(Object? value, String field) {
    if (value is Map<String, Object?>) return value;
    throw BackupFormatException('A la copia le faltan los datos de $field.');
  }

  static List<Object?> _list(Object? value, String field) {
    if (value is List) return value;
    throw BackupFormatException('A la copia le faltan los datos de $field.');
  }

  /// Cuántos días distintos cubre la copia. Es la cifra con la que el usuario
  /// reconoce lo que está a punto de restaurar.
  int get dayCount {
    return {
      ...entries.map((e) => MealEntry.dayKey(e.date)),
      ...trackers.keys,
    }.length;
  }
}
