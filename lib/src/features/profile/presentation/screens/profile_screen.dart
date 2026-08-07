import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/segmented_tabs.dart';
import '../../../backup/data/backup_service.dart';
import '../../../backup/presentation/widgets/backup_section.dart';
import '../../data/profile_repository.dart';
import '../../domain/profile.dart';
import '../controllers/profile_controller.dart';
import '../widgets/measure_dialog.dart';

/// Datos del usuario: peso, altura y objetivo nutricional.
///
/// Se abre desde la barra superior. Cada cambio se guarda al momento, sin
/// botón de confirmar: son tres datos sueltos, no un formulario.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.repository,
    this.backupService,
    this.onChanged,
    this.onRestored,
  });

  final ProfileRepository repository;

  /// Copia de seguridad, al final de la pantalla. Sin él esa sección no se
  /// pinta: los tests de las otras pantallas no tienen por qué montarla.
  final BackupService? backupService;

  /// Aviso de que el perfil ha cambiado, para que el diario recargue su
  /// objetivo de calorías al volver.
  final VoidCallback? onChanged;

  /// Aviso de que se ha restaurado una copia: eso reemplaza la base entera,
  /// no solo el perfil, así que quien nos abre recarga bastante más.
  final VoidCallback? onRestored;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileController _controller = ProfileController(
    repository: widget.repository,
  )..load();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _editWeight() async {
    final value = await MeasureDialog.show(
      context,
      title: 'Peso',
      label: 'Peso (kg)',
      initial: _controller.profile.weightKg,
      min: 25,
      max: 300,
    );
    if (value != null) await _save(weightKg: value);
  }

  Future<void> _editHeight() async {
    final value = await MeasureDialog.show(
      context,
      title: 'Altura',
      label: 'Altura (cm)',
      initial: _controller.profile.heightCm,
      min: 100,
      max: 250,
    );
    if (value != null) await _save(heightCm: value);
  }

  /// Cambia entre calcular las cifras y ponerlas a mano. Al pasar a manual por
  /// primera vez se parte de lo calculado: así el usuario corrige números
  /// razonables en vez de rellenar cuatro campos vacíos.
  Future<void> _changeMode(GoalMode mode) async {
    final profile = _controller.profile;
    if (mode == profile.goalMode) return;
    await _save(
      goalMode: mode,
      customCalories: mode == GoalMode.manual ? profile.calorieGoal : null,
      customProtein: mode == GoalMode.manual ? profile.proteinGoal : null,
      customCarbs: mode == GoalMode.manual ? profile.carbsGoal : null,
      customFat: mode == GoalMode.manual ? profile.fatGoal : null,
    );
  }

  Future<void> _editCalories() async {
    final value = await MeasureDialog.show(
      context,
      title: 'Calorías',
      label: 'Objetivo (kcal)',
      initial: _controller.profile.calorieGoal.toDouble(),
      min: 800,
      max: 8000,
    );
    if (value != null) await _save(customCalories: value.round());
  }

  Future<void> _editMacro(_MacroField field) async {
    final profile = _controller.profile;
    final value = await MeasureDialog.show(
      context,
      title: field.title,
      label: '${field.title} (g)',
      initial: field.valueOf(profile),
      min: 0,
      max: 1000,
    );
    if (value == null) return;
    await _save(
      customProtein: field == _MacroField.protein ? value : null,
      customCarbs: field == _MacroField.carbs ? value : null,
      customFat: field == _MacroField.fat ? value : null,
    );
  }

  Future<void> _save({
    double? weightKg,
    double? heightCm,
    NutritionGoal? goal,
    GoalMode? goalMode,
    int? customCalories,
    double? customProtein,
    double? customCarbs,
    double? customFat,
  }) async {
    await _controller.update(
      weightKg: weightKg,
      heightCm: heightCm,
      goal: goal,
      goalMode: goalMode,
      customCalories: customCalories,
      customProtein: customProtein,
      customCarbs: customCarbs,
      customFat: customFat,
    );
    widget.onChanged?.call();
  }

  /// Restaurar reemplaza la base entera, y el perfil que se está enseñando
  /// viene de ahí: hay que releerlo o la pantalla seguiría pintando el peso
  /// del móvil viejo. Se avisa además hacia arriba, que tiene más que recargar.
  void _onRestored() {
    _controller.load();
    widget.onRestored?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            if (_controller.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            final profile = _controller.profile;

            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.lg,
              ),
              children: [
                const SectionHeader(title: 'Medidas'),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _MeasureCard(
                        label: 'Peso',
                        value: _format(profile.weightKg),
                        unit: 'kg',
                        icon: Icons.monitor_weight_outlined,
                        onTap: _editWeight,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm + 4),
                    Expanded(
                      child: _MeasureCard(
                        label: 'Altura',
                        value: _format(profile.heightCm),
                        unit: 'cm',
                        icon: Icons.straighten_outlined,
                        onTap: _editHeight,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm + 4),
                _BmiCard(profile: profile),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(title: 'Objetivo'),
                const SizedBox(height: AppSpacing.md),
                SegmentedTabs<GoalMode>(
                  values: GoalMode.values,
                  selected: profile.goalMode,
                  labelOf: (mode) => mode.label,
                  onChanged: _changeMode,
                ),
                const SizedBox(height: AppSpacing.md),
                // En calculado el objetivo sale de las medidas; en manual son
                // cuatro cifras sueltas que el usuario teclea.
                if (!profile.usesCustomGoals) ...[
                  SegmentedTabs<NutritionGoal>(
                    values: NutritionGoal.values,
                    selected: profile.goal,
                    labelOf: (goal) => goal.label,
                    onChanged: (goal) => _save(goal: goal),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _CalorieGoalCard(profile: profile),
                ] else ...[
                  _CustomCalorieCard(profile: profile, onTap: _editCalories),
                  const SizedBox(height: AppSpacing.sm + 4),
                  Row(
                    children: [
                      for (final field in _MacroField.values) ...[
                        if (field != _MacroField.values.first)
                          const SizedBox(width: AppSpacing.sm + 4),
                        Expanded(
                          child: _MeasureCard(
                            label: field.title,
                            value: _format(field.valueOf(profile)),
                            unit: 'g',
                            icon: field.icon,
                            onTap: () => _editMacro(field),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                if (widget.backupService != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  BackupSection(
                    service: widget.backupService!,
                    onRestored: _onRestored,
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  /// Las medidas se enseñan sin decimales de relleno: 70 kg, no 70,0 kg.
  static String _format(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
  }
}

/// Los tres macros que se pueden fijar a mano, con lo que hace falta para
/// pintarlos y leer su valor vigente del perfil.
enum _MacroField {
  protein('Proteínas', Icons.egg_outlined),
  carbs('Carbohidratos', Icons.bakery_dining_outlined),
  fat('Grasas', Icons.water_drop_outlined);

  const _MacroField(this.title, this.icon);

  final String title;
  final IconData icon;

  double valueOf(Profile profile) {
    return switch (this) {
      _MacroField.protein => profile.proteinGoal,
      _MacroField.carbs => profile.carbsGoal,
      _MacroField.fat => profile.fatGoal,
    };
  }
}

/// Una medida modificable. Toda la tarjeta es el área de pulsación.
class _MeasureCard extends StatelessWidget {
  const _MeasureCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: palette.textTertiary),
                  const Spacer(),
                  // El lápiz avisa de que el dato se toca; el resto de
                  // tarjetas de la app no se pulsan.
                  Icon(
                    Icons.edit_outlined,
                    size: 15,
                    color: palette.textTertiary,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text.rich(
                TextSpan(
                  text: value,
                  style: theme.textTheme.headlineMedium,
                  children: [
                    TextSpan(
                      text: ' $unit',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              // "Carbohidratos" no cabe de una pieza en un tercio del ancho:
              // encoge lo justo antes que partirse o recortarse.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// El IMC que sale de las dos medidas. No se edita: se deduce.
class _BmiCard extends StatelessWidget {
  const _BmiCard({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Índice de masa corporal',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    profile.bmiLabel,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              profile.bmi.toStringAsFixed(1),
              style: theme.textTheme.titleLarge,
            ),
          ],
        ),
      ),
    );
  }
}

/// Las calorías que ha fijado el usuario. Avisa cuando los macros no suman
/// esa cifra, pero no corrige nada: cuál de las cuatro cifras cede es cosa
/// suya, y forzarlo movería un número que acaba de escribir.
class _CustomCalorieCard extends StatelessWidget {
  const _CustomCalorieCard({required this.profile, required this.onTap});

  final Profile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final fromMacros = profile.customMacroCalories;
    // Un margen de 50 kcal: los macros se teclean en gramos redondos y pedir
    // que cuadren al kcal sería un aviso permanente.
    final mismatch = (fromMacros - profile.calorieGoal).abs() > 50;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Objetivo diario',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: palette.textTertiary,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.edit_outlined,
                    size: 15,
                    color: palette.textTertiary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text.rich(
                    TextSpan(
                      text: '${profile.calorieGoal}',
                      style: theme.textTheme.headlineSmall,
                      children: [
                        TextSpan(
                          text: ' kcal',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: palette.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                mismatch
                    ? 'Tus macros suman $fromMacros kcal. Ajusta las cifras '
                          'si quieres que cuadren.'
                    : 'Cifras tuyas: tu peso y tu altura no intervienen.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: mismatch ? AppColors.danger : palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Las calorías que salen del objetivo elegido y de las medidas.
class _CalorieGoalCard extends StatelessWidget {
  const _CalorieGoalCard({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Objetivo diario',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                ),
                Text.rich(
                  TextSpan(
                    text: '${profile.calorieGoal}',
                    style: theme.textTheme.headlineSmall,
                    children: [
                      TextSpan(
                        text: ' kcal',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Calculado con tu peso, tu altura y una actividad ligera. '
              'Es el objetivo que marca el anillo del registro.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
