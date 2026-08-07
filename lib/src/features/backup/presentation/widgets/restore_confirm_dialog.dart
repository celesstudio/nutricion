import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_modal.dart';
import '../../domain/backup_data.dart';

/// Última parada antes de reemplazar los datos.
///
/// Enseña lo que trae el fichero —cuándo se hizo, cuántas comidas, cuántos
/// días— porque es lo único con lo que el usuario puede reconocer si es la
/// copia que cree. El nombre del fichero no basta: todas se llaman igual salvo
/// por la fecha.
class RestoreConfirmDialog extends StatelessWidget {
  const RestoreConfirmDialog({super.key, required this.data});

  final BackupData data;

  /// Devuelve `true` solo si el usuario confirma. Cerrar el diálogo de
  /// cualquier otra forma cuenta como no.
  static Future<bool?> show(BuildContext context, {required BackupData data}) {
    return AppModal.show<bool>(
      context,
      builder: (_) => RestoreConfirmDialog(data: data),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return AppModal(
      title: 'Restaurar copia',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Row(label: 'Fecha de la copia', value: _formatDate(data.exportedAt)),
          _Row(label: 'Comidas', value: '${data.entries.length}'),
          _Row(label: 'Días con registro', value: '${data.dayCount}'),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: theme.colorScheme.error.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppSpacing.radius),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Se borrará todo lo que tengas registrado ahora y se '
                    'sustituirá por esta copia.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: palette.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Restaurar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Fecha en formato corto castellano. Una copia sin fecha legible sigue
  /// sirviendo, así que no se rechaza: se dice que no se sabe.
  static String _formatDate(DateTime? date) {
    if (date == null) return 'Desconocida';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} a las $hour:$minute';
  }
}

/// Un dato de la copia, con la etiqueta a la izquierda y el valor a la derecha.
class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: context.palette.textTertiary,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
