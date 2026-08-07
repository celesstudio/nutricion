import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/backup_data.dart';
import 'backup_repository.dart';

/// El usuario cerró el selector de ficheros o la hoja de compartir sin elegir
/// nada. No es un error: la pantalla lo distingue para no enseñar un aviso
/// rojo a quien solo se ha echado atrás.
class BackupCancelled implements Exception {
  const BackupCancelled();
}

/// Guardar y recuperar la copia de seguridad como fichero.
///
/// Aquí vive todo lo que toca el sistema —el explorador de archivos, la hoja
/// de compartir, el disco—, separado de [BackupRepository], que solo habla con
/// la base de datos. Esa frontera es la que deja probar la lógica de la copia
/// sin simular medio Android.
class BackupService {
  BackupService({required BackupRepository repository})
    : _repository = repository;

  final BackupRepository _repository;

  /// Escribe la copia en un fichero temporal y abre la hoja de compartir para
  /// que el usuario la mande donde quiera (Drive, correo, Telegram).
  ///
  /// Se comparte en lugar de guardar directamente en el móvil porque una copia
  /// que vive en el mismo aparato que la app no protege del caso que importa:
  /// perder el teléfono o desinstalar.
  Future<void> exportAndShare() async {
    final data = await _repository.export();
    // Con sangría: la copia es del usuario, y puede querer abrirla o
    // arreglarla a mano. Ocupa más, pero un año de diario son unos cientos de
    // kilobytes.
    final json = const JsonEncoder.withIndent('  ').convert(data.toJson());

    final directory = await getTemporaryDirectory();
    final file = File(p.join(directory.path, _fileName()));
    await file.writeAsString(json);

    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        fileNameOverrides: [p.basename(file.path)],
        subject: 'Copia de seguridad de Nutrición',
      ),
    );
    if (result.status == ShareResultStatus.dismissed) {
      throw const BackupCancelled();
    }
  }

  /// Deja elegir un fichero de copia y devuelve lo que contiene, sin tocar
  /// todavía la base de datos: la pantalla enseña primero qué hay dentro y
  /// pide confirmación, porque restaurar borra lo que haya.
  Future<BackupData> pickBackup() async {
    final selection = await FilePicker.pickFiles(
      type: FileType.any,
      withData: true,
    );
    final file = selection?.files.singleOrNull;
    if (file == null) throw const BackupCancelled();

    final bytes = file.bytes;
    final contents = bytes != null
        ? utf8.decode(bytes, allowMalformed: true)
        // En escritorio el selector devuelve la ruta y no el contenido.
        : await File(file.path!).readAsString();

    final Object? decoded;
    try {
      decoded = jsonDecode(contents);
    } on FormatException {
      throw const BackupFormatException(
        'El fichero no es una copia de seguridad de Nutrición.',
      );
    }
    if (decoded is! Map<String, Object?>) {
      throw const BackupFormatException(
        'El fichero no es una copia de seguridad de Nutrición.',
      );
    }
    return BackupData.fromJson(decoded);
  }

  /// Vuelca sobre la base una copia ya leída y confirmada.
  Future<void> restore(BackupData data) => _repository.restore(data);

  /// Nombre con la fecha delante para que las copias se ordenen solas en la
  /// carpeta donde acaben.
  static String _fileName() {
    final now = DateTime.now();
    final stamp = [
      now.year.toString().padLeft(4, '0'),
      now.month.toString().padLeft(2, '0'),
      now.day.toString().padLeft(2, '0'),
    ].join('-');
    return 'nutricion-$stamp.json';
  }
}
