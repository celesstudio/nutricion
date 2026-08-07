import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/section_header.dart';
import '../../data/backup_service.dart';
import '../../domain/backup_data.dart';
import 'restore_confirm_dialog.dart';

/// La copia de seguridad, como bloque suelto para colgar de otra pantalla.
///
/// Vive al final del perfil: es lo único que había que configurar en la app, y
/// una pantalla entera para dos botones obligaba a buscarla detrás de un icono
/// aparte. Aquí cae donde el usuario ya viene a mirar sus datos.
class BackupSection extends StatefulWidget {
  const BackupSection({super.key, required this.service, this.onRestored});

  final BackupService service;

  /// Aviso de que los datos se han reemplazado, para que el diario y el
  /// historial vuelvan a leer de la base al salir de aquí.
  final VoidCallback? onRestored;

  @override
  State<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends State<BackupSection> {
  /// Bloquea las dos acciones mientras una está en marcha: exportar e
  /// importar a la vez dejaría la base a medias.
  bool _busy = false;

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.service.exportAndShare();
      _tell('Copia de seguridad creada.');
    } on BackupCancelled {
      // Se echó atrás en la hoja de compartir; no hay nada que decir.
    } on Object catch (error) {
      _tell(_messageFor(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Restaurar va en dos tiempos: primero se lee el fichero y se enseña qué
  /// trae, y solo después se toca la base. Así el usuario confirma sobre algo
  /// concreto ("14 comidas, 6 días") y no sobre un nombre de fichero, y una
  /// copia dañada se detecta antes de haber borrado nada.
  Future<void> _restore() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final data = await widget.service.pickBackup();
      if (!mounted) return;

      final confirmed = await RestoreConfirmDialog.show(context, data: data);
      if (confirmed != true) return;

      await widget.service.restore(data);
      widget.onRestored?.call();
      _tell('Datos restaurados.');
    } on BackupCancelled {
      // Cerró el selector de ficheros sin elegir.
    } on Object catch (error) {
      _tell(_messageFor(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Los fallos previstos ya traen su mensaje; del resto (permisos, disco
  /// lleno, un fichero ilegible) el usuario no saca nada, así que se le dice
  /// lo único que le sirve: que no se ha hecho y que sus datos siguen ahí.
  static String _messageFor(Object error) {
    if (error is BackupFormatException) return error.message;
    return 'No se ha podido completar la operación. Tus datos no han cambiado.';
  }

  void _tell(String message, {bool isError = false}) {
    if (!mounted) return;
    final theme = Theme.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? theme.colorScheme.error : null,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Copia de seguridad'),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Tus datos se guardan solo en este móvil. Si desinstalas la app '
          'o cambias de teléfono, se pierden: guarda una copia de vez en '
          'cuando.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: context.palette.textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _ActionCard(
          icon: Icons.ios_share_outlined,
          title: 'Guardar una copia',
          description:
              'Crea un fichero con todo tu historial y te deja enviarlo '
              'donde quieras.',
          enabled: !_busy,
          onTap: _export,
        ),
        const SizedBox(height: AppSpacing.sm + 4),
        _ActionCard(
          icon: Icons.settings_backup_restore_outlined,
          title: 'Restaurar una copia',
          description:
              'Recupera los datos de un fichero guardado. Reemplaza lo '
              'que tengas ahora.',
          enabled: !_busy,
          onTap: _restore,
        ),
      ],
    );
  }
}

/// Una acción de la sección: toda la tarjeta es el área de pulsación, igual
/// que las medidas del perfil.
class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Card(
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.textTertiary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
