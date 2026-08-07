import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_modal.dart';
import '../../../foods/data/food_repository.dart';
import '../../../foods/domain/food.dart';
import '../../../foods/presentation/widgets/food_search_dialog.dart';
import '../../domain/meal_entry.dart';

/// Formulario para dar de alta un alimento. Devuelve la entrada creada,
/// o null si se cancela.
///
/// Se puede rellenar de dos maneras, y conviven: a mano, como siempre, o
/// buscando el alimento en el catálogo ([foodRepository]) para que las
/// calorías y los macros se pongan solos. Lo buscado sigue siendo editable
/// después: los datos del catálogo son una base, no un dogma.
class AddEntryDialog extends StatefulWidget {
  const AddEntryDialog({
    super.key,
    required this.type,
    required this.day,
    this.foodRepository,
  });

  final MealType type;
  final DateTime day;

  /// Catálogo del que autorrellenar. Sin él el diálogo funciona igual que antes,
  /// solo a mano; así los tests que no van a la red no tienen que fingirlo.
  final FoodRepository? foodRepository;

  static Future<MealEntry?> show(
    BuildContext context, {
    required MealType type,
    required DateTime day,
    FoodRepository? foodRepository,
  }) {
    return AppModal.show<MealEntry>(
      context,
      builder: (_) =>
          AddEntryDialog(type: type, day: day, foodRepository: foodRepository),
    );
  }

  @override
  State<AddEntryDialog> createState() => _AddEntryDialogState();
}

class _AddEntryDialogState extends State<AddEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _calories = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  final _grams = TextEditingController();

  late MealType _type = widget.type;

  /// El alimento traído del catálogo, si se buscó uno. Es lo que da sentido al
  /// campo de cantidad, así que se conserva mientras el diálogo siga abierto.
  Food? _food;

  /// Si la cantidad puede seguir recalculando los macros.
  ///
  /// Se apaga en cuanto el usuario corrige un valor a mano: a partir de ahí
  /// los números son suyos, y reescalarlos borraría la corrección. El campo de
  /// cantidad no se esconde por ello —quitarlo de debajo del dedo a media
  /// edición desconcierta y da un salto de composición—, solo deja de mandar,
  /// y lo dice en su texto de ayuda.
  bool _autoScale = false;

  @override
  void dispose() {
    _name.dispose();
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _grams.dispose();
    super.dispose();
  }

  Future<void> _searchFood() async {
    final repository = widget.foodRepository;
    if (repository == null) return;

    final food = await FoodSearchDialog.show(context, repository: repository);
    if (food == null || !mounted) return;

    setState(() {
      _food = food;
      // Un alimento recién elegido vuelve a mandar sobre los macros, aunque
      // antes se hubiera corregido algo del anterior a mano.
      _autoScale = true;
      _name.text = food.displayName;
      _grams.text = _formatGrams(food.defaultGrams);
      _applyPortion(food.scaledTo(food.defaultGrams));
    });
  }

  /// Vuelca una ración ya escalada en los campos del formulario.
  void _applyPortion(FoodPortion portion) {
    _calories.text = '${portion.calories}';
    _protein.text = _formatMacro(portion.protein);
    _carbs.text = _formatMacro(portion.carbs);
    _fat.text = _formatMacro(portion.fat);
  }

  /// Recalcula al cambiar la cantidad. Una cantidad vacía o inválida no toca
  /// los macros: se está tecleando, y borrarlos a media pulsación sería
  /// desconcertante.
  void _onGramsChanged(String raw) {
    final food = _food;
    if (food == null || !_autoScale) return;
    final grams = double.tryParse(raw.replaceAll(',', '.'));
    if (grams == null || grams <= 0) return;
    setState(() => _applyPortion(food.scaledTo(grams)));
  }

  /// Qué contar bajo la cantidad. Son tres cosas distintas y solo cabe una:
  /// que se dejó de recalcular, que lo que hay es un estimado de receta media,
  /// o simplemente cómo funciona el campo.
  ///
  /// Manda el aviso de la edición a mano porque explica algo que el usuario
  /// acaba de provocar y podría tomar por un fallo; el del estimado se dice
  /// mientras las cifras sigan siendo las de la tabla, que es cuando importa.
  String get _gramsHelper {
    if (!_autoScale) {
      return 'Has ajustado los valores a mano: ya no se recalculan';
    }
    if (_food?.isEstimate ?? false) {
      return 'Estimado de una receta media: ajusta la cantidad, o corrige los '
          'valores si sabes los tuyos';
    }
    return 'Cambia la cantidad y se recalcula todo';
  }

  /// Corta el recálculo automático al editar un valor a mano. Ver [_autoScale].
  void _detachFood() {
    if (!_autoScale) return;
    setState(() => _autoScale = false);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final entry = MealEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: _name.text.trim(),
      type: _type,
      calories: int.parse(_calories.text),
      date: widget.day,
      protein: _parseMacro(_protein.text),
      carbs: _parseMacro(_carbs.text),
      fat: _parseMacro(_fat.text),
    );
    Navigator.of(context).pop(entry);
  }

  @override
  Widget build(BuildContext context) {
    return AppModal(
      title: 'Nuevo alimento',
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.foodRepository != null) ...[
              OutlinedButton.icon(
                onPressed: _searchFood,
                icon: const Icon(Icons.search),
                label: const Text('Buscar en el catálogo'),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            TextFormField(
              controller: _name,
              // El foco automático solo cuando no hay buscador: con él, el
              // primer gesto esperable es buscar, no teclear el nombre.
              autofocus: widget.foodRepository == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Alimento'),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Escribe un nombre'
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm + 4),
            DropdownButtonFormField<MealType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Comida'),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              items: [
                for (final type in MealType.values)
                  DropdownMenuItem(value: type, child: Text(type.label)),
              ],
              onChanged: (value) => setState(() => _type = value ?? _type),
            ),
            // La cantidad solo aparece con un alimento del catálogo detrás:
            // es lo único que la hace útil, porque sin valores por 100 g no
            // hay nada que escalar.
            if (_food != null) ...[
              const SizedBox(height: AppSpacing.sm + 4),
              TextFormField(
                controller: _grams,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  labelText: 'Cantidad (g)',
                  helperText: _gramsHelper,
                  // El aviso del estimado ocupa dos líneas en pantallas
                  // estrechas; sin esto se recorta a media frase.
                  helperMaxLines: 2,
                ),
                onChanged: _onGramsChanged,
              ),
            ],
            const SizedBox(height: AppSpacing.sm + 4),
            TextFormField(
              controller: _calories,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Calorías (kcal)'),
              onChanged: (_) => _detachFood(),
              validator: (value) {
                final parsed = int.tryParse(value ?? '');
                return parsed == null ? 'Introduce las calorías' : null;
              },
            ),
            const SizedBox(height: AppSpacing.sm + 4),
            Row(
              children: [
                Expanded(child: _macroField(_protein, 'Prot. (g)')),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: _macroField(_carbs, 'Carb. (g)')),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: _macroField(_fat, 'Grasa (g)')),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(onPressed: _submit, child: const Text('Añadir')),
          ],
        ),
      ),
    );
  }

  Widget _macroField(TextEditingController controller, String label) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
      onChanged: (_) => _detachFood(),
    );
  }

  /// Los macros se teclean con coma o con punto según el teclado; ambos valen.
  static double _parseMacro(String raw) =>
      double.tryParse(raw.replaceAll(',', '.')) ?? 0;

  static String _formatMacro(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  static String _formatGrams(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
}
