import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_modal.dart';
import '../../data/food_repository.dart';
import '../../domain/food.dart';
import '../controllers/food_search_controller.dart';

/// Buscador de alimentos del catálogo público. Devuelve el alimento elegido,
/// o null si se cierra sin elegir.
///
/// Ocupa casi toda la pantalla en lugar de crecer con el contenido: la lista
/// de resultados cambia de alto con cada búsqueda, y un diálogo que se estira
/// y encoge mientras se escribe se lee como un temblor.
class FoodSearchDialog extends StatefulWidget {
  const FoodSearchDialog({super.key, required this.repository});

  final FoodRepository repository;

  static Future<Food?> show(
    BuildContext context, {
    required FoodRepository repository,
  }) {
    return AppModal.show<Food>(
      context,
      builder: (_) => FoodSearchDialog(repository: repository),
    );
  }

  @override
  State<FoodSearchDialog> createState() => _FoodSearchDialogState();
}

class _FoodSearchDialogState extends State<FoodSearchDialog> {
  late final _controller = FoodSearchController(repository: widget.repository);
  final _field = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppModal(
      title: 'Buscar alimento',
      // Alto fijo por la misma razón: la lista manda sobre el tamaño y no
      // queremos que el diálogo lo persiga.
      heightFactor: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _field,
            autofocus: true,
            textInputAction: TextInputAction.search,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              // El ejemplo es un plato a propósito: es lo que la gente come
              // y lo que no esperaría poder buscar, así que lo enseña aquí.
              hintText: 'Arroz con pollo, yogur griego…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: ValueListenableBuilder(
                valueListenable: _field,
                builder: (context, value, _) {
                  if (value.text.isEmpty) return const SizedBox.shrink();
                  return IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Borrar',
                    onPressed: () {
                      _field.clear();
                      _controller.onQueryChanged('');
                    },
                  );
                },
              ),
            ),
            onChanged: _controller.onQueryChanged,
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => _body(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    // El indicador a pantalla completa solo cuando todavía no hay nada que
    // enseñar. Si ya llegaron los platos locales se pintan, y que la API siga
    // buscando se cuenta con la barra fina de abajo: taparlos con una rueda
    // sería fingir que no hay resultados cuando sí los hay.
    if (_controller.loading && _controller.results.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final error = _controller.error;
    if (error != null) {
      return _Message(
        icon: Icons.cloud_off,
        text: error,
        action: TextButton(
          onPressed: _controller.retry,
          child: const Text('Reintentar'),
        ),
      );
    }

    if (_controller.queryTooShort) {
      return const _Message(
        icon: Icons.search,
        text:
            'Escribe un plato o un alimento. Si es un plato casero te damos '
            'un estimado que luego puedes ajustar.',
      );
    }

    if (_controller.isEmpty) {
      return const _Message(
        icon: Icons.no_food,
        text:
            'No hemos encontrado ese alimento. Prueba con otro nombre, '
            'o añádelo a mano.',
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.zero,
            itemCount: _controller.results.length,
            separatorBuilder: (_, _) =>
                Divider(height: 1, color: context.palette.hairline),
            itemBuilder: (context, index) {
              final food = _controller.results[index];
              return _FoodTile(
                food: food,
                onTap: () => Navigator.of(context).pop(food),
              );
            },
          ),
        ),
        // Quedan fuentes por contestar: hay resultados en pantalla pero la
        // lista aún puede crecer. Una barra fina lo dice sin robar sitio ni
        // mover lo que ya se está leyendo.
        if (_controller.loading) const LinearProgressIndicator(minHeight: 2),
      ],
    );
  }
}

/// Una fila de resultado: el alimento, su marca y lo que aporta por 100 g.
class _FoodTile extends StatelessWidget {
  const _FoodTile({required this.food, required this.onTap});

  final Food food;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      title: Row(
        children: [
          Flexible(
            child: Text(
              food.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
          ),
          // El distintivo va pegado al nombre, no al pie: quien recorre la
          // lista tiene que poder saber de un vistazo cuáles son cifras de
          // etiqueta y cuáles una receta media.
          if (food.isEstimate) ...[
            const SizedBox(width: AppSpacing.xs),
            const _EstimateBadge(),
          ],
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (food.brand case final brand?)
            Text(
              brand,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: palette.textTertiary,
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            // Por 100 g, que es la referencia con la que se comparan dos
            // alimentos entre sí. La cantidad se elige en el paso siguiente.
            '${food.caloriesPer100g.round()} kcal · '
            'P ${_g(food.proteinPer100g)} · '
            'C ${_g(food.carbsPer100g)} · '
            'G ${_g(food.fatPer100g)} (100 g)',
            style: theme.textTheme.bodySmall?.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
      trailing: Icon(Icons.chevron_right, color: palette.textTertiary),
    );
  }

  static String _g(double value) {
    final rounded = (value * 10).round() / 10;
    return rounded == rounded.roundToDouble()
        ? '${rounded.toStringAsFixed(0)} g'
        : '${rounded.toStringAsFixed(1)} g';
  }
}

/// Marca de que las cifras son una estimación y no una etiqueta.
///
/// Se deja en gris, no en el color de acento: es una advertencia discreta, y
/// pintarla de vivo la convertiría en un reclamo cuando lo que dice es «fíate
/// menos de esto».
class _EstimateBadge extends StatelessWidget {
  const _EstimateBadge();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(AppSpacing.xs),
      ),
      child: Text(
        'estimado',
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: palette.textTertiary),
      ),
    );
  }
}

/// Aviso centrado con un icono: sirve para el estado inicial, el vacío y el
/// de error, que solo se diferencian en el texto y en si ofrecen una acción.
class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: palette.textTertiary),
            const SizedBox(height: AppSpacing.md),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: palette.textSecondary,
              ),
            ),
            if (action case final action?) ...[
              const SizedBox(height: AppSpacing.sm),
              action,
            ],
          ],
        ),
      ),
    );
  }
}
