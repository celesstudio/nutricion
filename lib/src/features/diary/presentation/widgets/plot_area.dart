import 'package:flutter/material.dart';

/// Zona de barras de un gráfico: o el alto de siempre, o todo el que le den.
///
/// Los dos gráficos del historial —calorías y macros— se pintan en dos sitios
/// con necesidades distintas. Suelto, cada uno vale lo que ocupa su contenido
/// y la zona de barras se queda en su alto de serie. En el historial, en
/// cambio, las cuatro tarjetas se reparten la pantalla para que quepan sin
/// desplazar, y la zona de barras es lo que estira o encoge para cuadrar: es
/// la única parte del gráfico que se lee igual a cualquier alto, mientras que
/// el título, la leyenda y las etiquetas piden lo suyo y no lo sueltan.
class PlotArea extends StatelessWidget {
  const PlotArea({
    super.key,
    required this.expand,
    required this.height,
    required this.child,
  });

  /// Llenar el alto disponible en vez de quedarse en [height].
  final bool expand;

  /// Alto de la zona de barras cuando no se estira.
  final double height;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (expand) return Expanded(child: child);
    return SizedBox(height: height, child: child);
  }
}
