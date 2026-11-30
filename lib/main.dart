import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import 'app_state.dart';
import 'pages/player_page.dart';
import 'pages/playlist_panel.dart';
import 'pages/settings_page.dart';
import 'widgets/aurora_menu_bar.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await windowManager.ensureInitialized();

  const options = WindowOptions(
    size: Size(1180, 720),
    minimumSize: Size(900, 560),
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

  // "Abrir con" desde el Explorador de Windows: los argumentos son rutas.
  if (args.isNotEmpty) await state.openFiles(args);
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

            ThemeData theme(ColorScheme cs) {
              final menuShape = RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              );
              return ThemeData(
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
                tooltipTheme: TooltipThemeData(
                  waitDuration: const Duration(milliseconds: 500),
                  decoration: BoxDecoration(
                    color: cs.inverseSurface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: TextStyle(color: cs.onInverseSurface, fontSize: 12),
                ),
                snackBarTheme: SnackBarThemeData(
                  behavior: SnackBarBehavior.floating,
                  width: 360,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                menuBarTheme: MenuBarThemeData(
                  style: MenuStyle(
                    backgroundColor: WidgetStatePropertyAll(cs.surfaceContainer),
                    surfaceTintColor:
                        const WidgetStatePropertyAll(Colors.transparent),
                    elevation: const WidgetStatePropertyAll(0),
                    shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
                    padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 8)),
                  ),
                ),
                menuTheme: MenuThemeData(
                  style: MenuStyle(
                    backgroundColor: WidgetStatePropertyAll(cs.surfaceContainer),
                    surfaceTintColor:
                        const WidgetStatePropertyAll(Colors.transparent),
                    elevation: const WidgetStatePropertyAll(4),
                    shape: WidgetStatePropertyAll(menuShape),
                    padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(vertical: 6)),
                  ),
                ),
                menuButtonTheme: MenuButtonThemeData(
                  style: ButtonStyle(
                    shape: WidgetStatePropertyAll(RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    )),
                  ),
                ),
                dividerTheme: DividerThemeData(color: cs.outlineVariant),
              );
            }

            return MaterialApp(
              title: 'Aurora Player',
              debugShowCheckedModeBanner: false,
              scaffoldMessengerKey: state.messengerKey,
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

  Map<ShortcutActivator, VoidCallback> _bindings(BuildContext context) => {
        const SingleActivator(LogicalKeyboardKey.space): app.togglePlay,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => app.seekBy(-5),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => app.seekBy(5),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, control: true): () =>
            app.seekBy(-60),
        const SingleActivator(LogicalKeyboardKey.arrowRight, control: true): () =>
            app.seekBy(60),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => app.volumeBy(5),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            app.volumeBy(-5),
        const SingleActivator(LogicalKeyboardKey.keyM): app.toggleMute,
        const SingleActivator(LogicalKeyboardKey.keyF): app.toggleFullscreen,
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (app.fullscreen) app.setFullscreen(false);
        },
        const SingleActivator(LogicalKeyboardKey.keyN): app.next,
        const SingleActivator(LogicalKeyboardKey.keyP): app.previous,
        const SingleActivator(LogicalKeyboardKey.keyS): app.stop,
        const SingleActivator(LogicalKeyboardKey.keyL): app.cycleRepeat,
        const SingleActivator(LogicalKeyboardKey.keyR): app.toggleShuffle,
        const SingleActivator(LogicalKeyboardKey.bracketLeft): () =>
            app.rateStep(-1),
        const SingleActivator(LogicalKeyboardKey.bracketRight): () =>
            app.rateStep(1),
        const SingleActivator(LogicalKeyboardKey.equal): () => app.setRate(1.0),
        const SingleActivator(LogicalKeyboardKey.keyO, control: true):
            app.pickAndOpen,
        const SingleActivator(LogicalKeyboardKey.keyO, control: true, shift: true):
            app.pickAndAdd,
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            app.pickFolderAndOpen,
        const SingleActivator(LogicalKeyboardKey.keyL, control: true): () =>
            app.setShowPlaylist(!app.showPlaylist),
        const SingleActivator(LogicalKeyboardKey.keyH, control: true):
            app.toggleMinimal,
        const SingleActivator(LogicalKeyboardKey.keyP, control: true): () =>
            showSettingsDialog(context, app),
        const SingleActivator(LogicalKeyboardKey.keyQ, control: true): () =>
            windowManager.close(),
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final fs = app.fullscreen;
        final showMenu = !fs && !app.minimal;
        final showPanel = app.showPlaylist && !fs && !app.minimal;
        return Scaffold(
          backgroundColor: fs ? Colors.black : cs.surface,
          body: CallbackShortcuts(
            bindings: _bindings(context),
            child: Focus(
              autofocus: true,
              child: Column(
                children: [
                  AnimatedSize(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: showMenu
                        ? AuroraMenuBar(app: app)
                        : const SizedBox(width: double.infinity),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(child: PlayerPage(app: app)),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeInOutCubicEmphasized,
                          width: showPanel ? 340 : 0,
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.centerLeft,
                              minWidth: 340,
                              maxWidth: 340,
                              child: PlaylistPanel(app: app),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
