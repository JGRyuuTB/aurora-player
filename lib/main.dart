import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import 'app_state.dart';
import 'pages/player_page.dart';
import 'pages/recents_page.dart';
import 'pages/settings_page.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await windowManager.ensureInitialized();

  const options = WindowOptions(
    size: Size(1180, 720),
    minimumSize: Size(760, 520),
    center: true,
    title: 'Aurora Player',
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  final prefs = await SharedPreferences.getInstance();
  final state = AppState(prefs);
  runApp(AuroraApp(state: state));

  // "Abrir con" desde el Explorador de Windows: el primer argumento es la ruta.
  if (args.isNotEmpty) await state.openFile(args.first);
}

class AuroraApp extends StatelessWidget {
  const AuroraApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        return ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            ColorScheme scheme(Brightness b, ColorScheme? dynamic) {
              if (state.useSystemAccent && dynamic != null) return dynamic;
              return ColorScheme.fromSeed(seedColor: state.seed, brightness: b);
            }

            ThemeData theme(ColorScheme cs) => ThemeData(
                  useMaterial3: true,
                  colorScheme: cs,
                  fontFamily: 'Segoe UI',
                  visualDensity: VisualDensity.standard,
                  cardTheme: CardThemeData(
                    elevation: 0,
                    color: cs.surfaceContainerHigh,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  navigationRailTheme: NavigationRailThemeData(
                    backgroundColor: cs.surface,
                    indicatorColor: cs.secondaryContainer,
                  ),
                );

            return MaterialApp(
              title: 'Aurora Player',
              debugShowCheckedModeBanner: false,
              themeMode: state.themeMode,
              theme: theme(scheme(Brightness.light, lightDynamic)),
              darkTheme: theme(scheme(Brightness.dark, darkDynamic)),
              home: Shell(app: state),
            );
          },
        );
      },
    );
  }
}

class Shell extends StatelessWidget {
  const Shell({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= 1000;
        final fs = app.fullscreen;
        return Scaffold(
          backgroundColor: fs ? Colors.black : cs.surface,
          body: Row(
            children: [
              if (!fs)
                NavigationRail(
                  extended: wide,
                  selectedIndex: app.pageIndex,
                  onDestinationSelected: app.setPage,
                  labelType: wide
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: wide
                        ? FloatingActionButton.extended(
                            onPressed: app.pickAndOpen,
                            icon: const Icon(Icons.folder_open_rounded),
                            label: const Text('Abrir video'),
                          )
                        : FloatingActionButton(
                            tooltip: 'Abrir video (Ctrl+O)',
                            onPressed: app.pickAndOpen,
                            child: const Icon(Icons.folder_open_rounded),
                          ),
                  ),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.play_circle_outline_rounded),
                      selectedIcon: Icon(Icons.play_circle_rounded),
                      label: Text('Reproductor'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.history_rounded),
                      selectedIcon: Icon(Icons.history_toggle_off_rounded),
                      label: Text('Recientes'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.tune_rounded),
                      selectedIcon: Icon(Icons.tune_rounded),
                      label: Text('Ajustes'),
                    ),
                  ],
                ),
              Expanded(
                child: Padding(
                  padding: fs
                      ? EdgeInsets.zero
                      : const EdgeInsets.fromLTRB(0, 12, 12, 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(fs ? 0 : 28),
                    child: IndexedStack(
                      index: app.pageIndex,
                      children: [
                        PlayerPage(app: app),
                        RecentsPage(app: app),
                        SettingsPage(app: app),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
