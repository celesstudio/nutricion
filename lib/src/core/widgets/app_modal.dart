import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';

/// Diálogo flotante centrado. Es la única forma de la app de pedir algo por
/// encima de la pantalla: no usamos hojas que suben desde abajo.
///
/// Centrar en lugar de anclar abajo mantiene el foco donde ya está mirando el
/// usuario y evita que el teclado empuje el contenido fuera de vista: al
/// abrirse el teclado el diálogo se encoge y desplaza por dentro en lugar de
/// desplazarse entero.
class AppModal extends StatelessWidget {
  const AppModal({
    super.key,
    required this.title,
    required this.child,
    this.heightFactor,
  });

  final String title;

  /// Cuerpo del diálogo. Se desplaza solo si no cabe, salvo que se fije
  /// [heightFactor], en cuyo caso se le da el alto entero y se ocupa él de
  /// desplazarse (una lista larga, por ejemplo).
  final Widget child;

  /// Fracción del alto disponible que ocupa el diálogo. Sin ella crece con su
  /// contenido, que es lo normal en un formulario corto.
  final double? heightFactor;

  /// Abre el diálogo y devuelve lo que se le pase a `Navigator.pop`.
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
  }) {
    return showDialog<T>(
      context: context,
      // Se cierra tocando fuera, como se cerraba la hoja arrastrándola.
      barrierDismissible: true,
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final media = MediaQuery.of(context);

    // El alto que queda libre con el teclado abierto. El diálogo nunca pasa de
    // ahí: por debajo de ese límite es su cuerpo el que se desplaza.
    final available =
        media.size.height - media.viewInsets.bottom - AppSpacing.xxl * 2;
    final maxHeight = available.clamp(240.0, media.size.height);

    return Dialog(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.lg,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        side: BorderSide(color: palette.hairline),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: heightFactor == null
              ? maxHeight
              : maxHeight * heightFactor!.clamp(0.0, 1.0),
          // Los diálogos de la marca son estrechos: en tableta no se estiran
          // hasta hacerse ilegibles.
          maxWidth: 460,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.sm,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title, style: theme.textTheme.headlineSmall),
                  ),
                  // Sin asidero que arrastrar, el cierre tiene que estar a la
                  // vista: tocar fuera no es un gesto que todo el mundo pruebe.
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: heightFactor == null
                    ? SingleChildScrollView(child: child)
                    : child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
