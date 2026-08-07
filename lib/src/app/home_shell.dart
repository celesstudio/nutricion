import 'package:flutter/material.dart';

import '../features/backup/data/backup_service.dart';
import '../features/diary/data/diary_repository.dart';
import '../features/diary/presentation/screens/diary_screen.dart';
import '../features/diary/presentation/screens/history_screen.dart';
import '../features/foods/data/food_repository.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/presentation/screens/profile_screen.dart';
import 'widgets/app_top_bar.dart';

/// Contenedor de las dos secciones de la app con la barra de navegación.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.repository,
    required this.profileRepository,
    this.foodRepository,
    this.backupService,
  });

  final DiaryRepository repository;
  final ProfileRepository profileRepository;

  /// Catálogo del que autorrellenar los alimentos. Ver [DiaryScreen].
  final FoodRepository? foodRepository;

  /// Copia de seguridad. Sin él el perfil no enseña esa sección: los tests de
  /// las otras pantallas no tienen por qué montarla.
  final BackupService? backupService;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _diaryKey = GlobalKey<DiaryScreenState>();
  final _historyKey = GlobalKey<HistoryScreenState>();
  final _pageController = PageController();

  int _index = 0;

  /// El historial solo se recarga cuando se vuelve a él tras haber tocado
  /// el diario: recalcular en cada cambio de pestaña sería trabajo de más.
  bool _historyStale = false;

  /// Y al revés: desde el historial se puede corregir el día de hoy, y
  /// entonces es el registro el que se ha quedado viejo.
  bool _diaryStale = false;

  /// Abre el perfil, que es también donde vive la copia de seguridad. Al
  /// volver, si se ha tocado algo, se recargan las dos secciones: el objetivo
  /// de calorías sale de ahí y lo usan ambas.
  ///
  /// Restaurar una copia va más lejos —reemplaza la base entera—, así que
  /// además marca el historial: lo que hubiera en pantalla ya no existe.
  Future<void> _openProfile() async {
    var changed = false;
    var restored = false;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileScreen(
          repository: widget.profileRepository,
          backupService: widget.backupService,
          onChanged: () => changed = true,
          onRestored: () => restored = true,
        ),
      ),
    );
    if (restored) _historyStale = true;
    if ((!changed && !restored) || !mounted) return;
    await _diaryKey.currentState?.refresh();
    // El historial no depende del perfil para sus cifras, pero sí para la
    // línea de objetivo de la gráfica, que se redibuja al reconstruir.
    setState(() {});
  }

  /// Desde la barra de navegación: lleva el arrastre hasta la página pedida.
  /// El estado lo actualiza [_onPageChanged], al que llega la animación.
  void _selectTab(int index) {
    // El indicador de la barra se mueve ya, sin esperar a que acabe el
    // desplazamiento: pulsar tiene que responder al momento.
    if (index != _index) setState(() => _index = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  /// Aterrizaje en una página, venga del arrastre o de la barra.
  void _onPageChanged(int index) {
    setState(() => _index = index);
    if (index == 0 && _diaryStale) {
      _diaryStale = false;
      _diaryKey.currentState?.refresh();
    }
    if (index == 1 && _historyStale) {
      _historyStale = false;
      _historyKey.currentState?.refresh();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // AppBar único para toda la app: las pantallas solo aportan su cuerpo.
      appBar: AppTopBar(onProfile: _openProfile),
      // Las dos secciones se pasan arrastrando de lado, además de con la
      // barra. Ninguna se descarta al salir de ella, así que el estado
      // (periodo elegido en el historial) sigue donde estaba al volver.
      body: SafeArea(
        child: PageView(
          controller: _pageController,
          onPageChanged: _onPageChanged,
          children: [
            _KeepAlive(
              child: DiaryScreen(
                key: _diaryKey,
                repository: widget.repository,
                profileRepository: widget.profileRepository,
                foodRepository: widget.foodRepository,
                onChanged: () => _historyStale = true,
              ),
            ),
            _KeepAlive(
              child: HistoryScreen(
                key: _historyKey,
                repository: widget.repository,
                foodRepository: widget.foodRepository,
                // El registro es quien tiene el objetivo ya cargado; el
                // historial se limita a trazarlo.
                goal: _diaryKey.currentState?.calorieGoal ?? 2000,
                // Corregir un día pasado puede tocar el de hoy, que es el que
                // pinta el registro: hay que recargarlo al volver.
                onChanged: () => _diaryStale = true,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.restaurant_outlined),
            selectedIcon: Icon(Icons.restaurant),
            label: 'Registro',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Historial',
          ),
        ],
      ),
    );
  }
}

/// Mantiene viva una página del [PageView] cuando queda fuera de vista. Sin
/// esto el PageView la desmonta y se perdería su estado (el periodo elegido en
/// el historial), que es justo lo que conservaba el IndexedStack anterior.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
