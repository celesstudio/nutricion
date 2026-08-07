import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_modal.dart';

/// Diálogo para corregir una medida del perfil (peso o altura). Devuelve el
/// valor nuevo, o null si se cancela.
class MeasureDialog extends StatefulWidget {
  const MeasureDialog({
    super.key,
    required this.title,
    required this.label,
    required this.initial,
    required this.min,
    required this.max,
  });

  final String title;

  /// Rótulo del campo, con su unidad ("Peso (kg)").
  final String label;

  final double initial;

  /// Márgenes admitidos. Fuera de ellos la medida sería un error de tecleo, y
  /// un peso o una altura absurdos falsearían el objetivo de calorías.
  final double min;
  final double max;

  static Future<double?> show(
    BuildContext context, {
    required String title,
    required String label,
    required double initial,
    required double min,
    required double max,
  }) {
    return AppModal.show<double>(
      context,
      builder: (_) => MeasureDialog(
        title: title,
        label: label,
        initial: initial,
        min: min,
        max: max,
      ),
    );
  }

  @override
  State<MeasureDialog> createState() => _MeasureDialogState();
}

class _MeasureDialogState extends State<MeasureDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _value = TextEditingController(
    // Sin decimales de relleno: 70 se edita como "70", no como "70.0".
    text: _format(widget.initial),
  );

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(double.parse(_value.text.replaceAll(',', '.')));
  }

  String? _validate(String? raw) {
    final parsed = double.tryParse((raw ?? '').replaceAll(',', '.'));
    if (parsed == null) return 'Introduce un número';
    if (parsed < widget.min || parsed > widget.max) {
      return 'Entre ${_format(widget.min)} y ${_format(widget.max)}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AppModal(
      title: widget.title,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _value,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(labelText: widget.label),
              onFieldSubmitted: (_) => _submit(),
              validator: _validate,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(onPressed: _submit, child: const Text('Guardar')),
          ],
        ),
      ),
    );
  }

  static String _format(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }
}
