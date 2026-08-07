import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';

/// Barra superior común a toda la app: logo y perfil.
/// Es igual en todas las pantallas, así que no depende de la pestaña activa.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({super.key, this.onProfile});

  final VoidCallback? onProfile;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppBar(
      // El icono de la app, decorativo: no abre nada.
      //
      // Va contra la marca suelta, no contra la imagen del splash: esa lleva
      // el lema debajo, y a este tamaño no se leería.
      // El relleno es mayor que el de un icono normal a proposito: esta marca
      // llena su lienzo de borde a borde, mientras que la del splash traia
      // aire alrededor. Sin compensarlo aqui se veria bastante mas grande.
      leading: const Padding(
        padding: EdgeInsets.all(15.5),
        child: Image(
          image: AssetImage('assets/branding/nutricion_src.png'),
          fit: BoxFit.contain,
        ),
      ),
      // Marca provisional: aquí irá el logotipo cuando exista. Entretanto, el
      // nombre en el serif editorial de la marca, con el punto en oro.
      title: Text.rich(
        TextSpan(
          text: 'CelesStudio',
          children: [
            TextSpan(
              text: '.',
              style: TextStyle(color: theme.colorScheme.primary),
            ),
          ],
        ),
        style: theme.textTheme.headlineSmall?.copyWith(
          letterSpacing: 0.5,
          color: context.palette.textPrimary,
        ),
      ),
      actions: [
        // La copia de seguridad ya no tiene icono propio: vive al final del
        // perfil, que es la única pantalla con cosas que configurar.
        IconButton(
          onPressed: onProfile,
          icon: const Icon(Icons.account_circle_outlined),
          tooltip: 'Perfil',
        ),
      ],
    );
  }
}
