import 'package:flutter/foundation.dart';

import '../../data/profile_repository.dart';
import '../../domain/profile.dart';

/// Estado del perfil del usuario.
class ProfileController extends ChangeNotifier {
  ProfileController({required ProfileRepository repository})
    : _repository = repository;

  final ProfileRepository _repository;

  Profile _profile = Profile.initial;
  bool _loading = true;

  Profile get profile => _profile;
  bool get loading => _loading;

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    _profile = await _repository.load();
    _loading = false;
    notifyListeners();
  }

  /// Guarda los cambios que lleguen. El estado se actualiza antes de escribir
  /// para que los campos no reboten al valor anterior mientras se persiste.
  Future<void> update({
    double? weightKg,
    double? heightCm,
    NutritionGoal? goal,
    GoalMode? goalMode,
    int? customCalories,
    double? customProtein,
    double? customCarbs,
    double? customFat,
  }) async {
    _profile = _profile.copyWith(
      weightKg: weightKg,
      heightCm: heightCm,
      goal: goal,
      goalMode: goalMode,
      customCalories: customCalories,
      customProtein: customProtein,
      customCarbs: customCarbs,
      customFat: customFat,
    );
    notifyListeners();
    await _repository.save(_profile);
  }
}
