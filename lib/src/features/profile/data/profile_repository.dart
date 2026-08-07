import '../domain/profile.dart';

/// Origen de datos del perfil. Como solo hay un usuario, no hace falta
/// identificarlo: se lee y se escribe el único perfil que existe.
abstract class ProfileRepository {
  /// Perfil guardado, o [Profile.initial] si todavía no se ha rellenado.
  Future<Profile> load();

  Future<void> save(Profile profile);
}

class InMemoryProfileRepository implements ProfileRepository {
  InMemoryProfileRepository({Profile? seed}) : _profile = seed;

  Profile? _profile;

  @override
  Future<Profile> load() async => _profile ?? Profile.initial;

  @override
  Future<void> save(Profile profile) async {
    _profile = profile;
  }
}
