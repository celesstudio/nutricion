import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../features/backup/data/backup_repository.dart';
import '../features/backup/data/backup_service.dart';
import '../features/diary/data/sqlite_diary_repository.dart';
import '../features/foods/data/combined_food_repository.dart';
import '../features/foods/data/dish_repository.dart';
import '../features/foods/data/open_food_facts_repository.dart';
import '../features/profile/data/sqlite_profile_repository.dart';
import 'home_shell.dart';

class NutricionApp extends StatefulWidget {
  const NutricionApp({super.key});

  @override
  State<NutricionApp> createState() => _NutricionAppState();
}

class _NutricionAppState extends State<NutricionApp> {
  // Un único repositorio para toda la vida de la app: abre la base de datos
  // una vez en lugar de en cada reconstrucción.
  final _repository = SqliteDiaryRepository();
  final _profileRepository = SqliteProfileRepository();

  // La copia de seguridad va contra la base entera, no contra los dos
  // repositorios de arriba: exportar necesita leerlo todo de una vez, y
  // restaurar reemplazarlo dentro de una transacción.
  final _backupService = BackupService(repository: SqliteBackupRepository());

  // El catálogo de alimentos vive lo mismo que la app: reaprovecha la conexión
  // HTTP entre búsquedas en lugar de abrir una por diálogo, y la tabla de platos
  // se lee del asset una sola vez.
  //
  // Son dos fuentes porque se busca de dos maneras. Quien apunta lo que ha
  // comido escribe «arroz con pollo», y eso no está en Open Food Facts, que es
  // un catálogo de productos con código de barras: para esos platos responde
  // la tabla local con un estimado. Va primero por eso mismo.
  final _foodRepository = CombinedFoodRepository([
    DishRepository(),
    OpenFoodFactsRepository(),
  ]);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nutrición',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      // El diseño nace en oscuro; el claro existe, pero no es lo que se ve al
      // abrir. Cuando haya ajustes, esto pasará a ser una preferencia.
      themeMode: ThemeMode.dark,
      home: HomeShell(
        repository: _repository,
        profileRepository: _profileRepository,
        foodRepository: _foodRepository,
        backupService: _backupService,
      ),
    );
  }
}
