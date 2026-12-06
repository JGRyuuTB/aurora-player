import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';
import 'pages/credits_page.dart';

import 'app_state.dart';
import 'pages/player_page.dart';
import 'pages/playlist_panel.dart';
import 'pages/settings_page.dart';
import 'pages/welcome_overlay.dart';
import 'widgets/player_dialogs.dart';
import 'widgets/xlc_menu_bar.dart';

/// Lee el acento de Windows ANTES del primer frame y lo guarda en caché,
/// así la app arranca ya con su color definitivo (sin parpadeos).
Future<Color?> _loadAccent(SharedPreferences prefs) async {
  try {
    final accent = await DynamicColorPlugin.getAccentColor()
        .timeout(const Duration(milliseconds: 180));
    if (accent != null) {
      await prefs.setInt('accent', accent.value);
      return accent;
    }
  } catch (_) {}
  final cached = prefs.getInt('accent');
  return cached != null ? Color(cached) : null;
}

/// El instalador escribe `install.id` junto al .exe solo en instalaciones
/// nuevas (el desinstalador lo elimina con la carpeta). Si difiere del guardado
/// en las preferencias, es una instalación distinta: se vuelve a mostrar la
/// bienvenida aunque queden preferencias antiguas en %APPDATA%.
Future<void> _syncInstallId(SharedPreferences prefs) async {
  try {
    final dir = File(Platform.resolvedExecutable).parent.path;
    final file = File('$dir${Platform.pathSeparator}install.id');
    if (!await file.exists()) return;
    final id = (await file.readAsString()).trim();
    if (id.isEmpty || prefs.getString('installId') == id) return;
    await prefs.remove('onboarded');
    await prefs.remove('creditsSeen');
    await prefs.setString('installId', id);
  } catch (_) {}
}

File _instancePortFile() => File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}xlc_m3_player_instance.port',
    );

/// Intenta enviar los argumentos a una instancia ya abierta.
/// Devuelve `true` si la instancia existente respondió.
Future<bool> _forwardArgsToRunningInstance(List<String> args) async {
  final file = _instancePortFile();
  try {
    if (!await file.exists()) return false;
    final port = int.tryParse((await file.readAsString()).trim());
    if (port == null || port <= 0) return false;
    final socket = await Socket.connect(
      InternetAddress.loopbackIPv4,
      port,
      timeout: const Duration(milliseconds: 350),
    );
    socket.writeln(jsonEncode(args));
    await socket.flush();
    await socket.close();
    return true;
  } catch (_) {
    return false;
  }
}

/// Inicia el servidor local para recibir archivos desde nuevas invocaciones.
Future<ServerSocket?> _startSingleInstanceServer(
  void Function(List<String> paths) onArgs,
) async {
  try {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    await _instancePortFile().writeAsString(server.port.toString());
    server.listen((socket) async {
      try {
        final payload = await utf8.decoder.bind(socket).join();
        for (final line in const LineSplitter().convert(payload)) {
          if (line.trim().isEmpty) continue;
          final decoded = jsonDecode(line);
          if (decoded is List) {
            final paths = decoded.whereType<String>().where((p) => p.isNotEmpty).toList();
            onArgs(paths);
          }
        }
      } catch (_) {} finally {
        await socket.close();
      }
    });
    return server;
  } catch (_) {
    return null;
  }
}

Future<void> main(List<String> args) async {
  if (await _forwardArgsToRunningInstance(args)) {
    exit(0);
  }
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await _syncInstallId(prefs);
  final accent = await _loadAccent(prefs);
  await windowManager.ensureInitialized();

  // La ventana se mantiene oculta hasta que el primer frame esté dibujado.
  final savedW = prefs.getDouble('windowWidth');
  final savedH = prefs.getDouble('windowHeight');
  final savedX = prefs.getDouble('windowX');
  final savedY = prefs.getDouble('windowY');
  final hasSavedBounds = savedW != null &&
      savedH != null &&
      savedW >= 900 &&
      savedH >= 560;
  final hasSavedPos =
      savedX != null && savedY != null && savedX > -100 && savedY > -100;

  await windowManager.waitUntilReadyToShow(
    WindowOptions(
      size: hasSavedBounds ? Size(savedW, savedH) : const Size(1180, 720),
      minimumSize: const Size(900, 560),
      center: !hasSavedPos,
      title: 'XLC M3 Player',
    ),
    () async {
      if (hasSavedPos) {
        await windowManager.setPosition(Offset(savedX, savedY));
      }
    },
  );

  final state = AppState(prefs, accent);
  if (state.alwaysOnTop) await windowManager.setAlwaysOnTop(true);
  final instanceServer = await _startSingleInstanceServer((paths) async {
    if (paths.isNotEmpty) {
      await state.openFiles(paths);
    }
    if (await windowManager.isMinimized()) {
      await windowManager.restore();
    }
    await windowManager.show();
    await windowManager.focus();
  });
  runApp(XlcApp(state: state, instanceServer: instanceServer));
  // La ventana nativa sigue oculta hasta que Flutter ya rasterizó su primer
  // frame: no se ve ninguna ventana negra/blanca vacía al abrir.
  WidgetsBinding.instance.waitUntilFirstFrameRasterized.then((_) async {
    if (prefs.getBool('windowMaximized') ?? false) {
      await windowManager.maximize();
    }
    await windowManager.show();
    await windowManager.focus();
  });

  // Si Windows lanzó la app con archivos, esa orden tiene prioridad sobre
  // la restauración de la sesión anterior para evitar dos aperturas simultáneas.
  if (args.isNotEmpty) {
    state.openFiles(args);
  } else {
    state.restoreSession();
  }
  state.checkUpdatesOnStart();
}


const _xlcSupportedLocales = <Locale>[
  Locale('es'), Locale('en'), Locale('pt'), Locale('fr'), Locale('de'),
  Locale('it'), Locale('nl'), Locale('ru'), Locale('uk'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'TW'),
  Locale('ja'), Locale('ko'), Locale('ar'), Locale('hi'), Locale('tr'),
  Locale('pl'), Locale('id'), Locale('vi'),
];

Locale _localeFromCode(String code) {
  if (code == 'zh_TW') {
    return const Locale.fromSubtags(
      languageCode: 'zh', scriptCode: 'Hant', countryCode: 'TW',
    );
  }
  return Locale(code);
}

class XlcApp extends StatelessWidget {
  const XlcApp({super.key, required this.state, this.instanceServer});
  final AppState state;
  final ServerSocket? instanceServer;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            ColorScheme scheme(Brightness b) =>
                ColorScheme.fromSeed(seedColor: state.seed, brightness: b);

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
              title: 'XLC M3 Player',
              locale: state.languageCode == 'system' ? null : _localeFromCode(state.languageCode),
              supportedLocales: _xlcSupportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              debugShowCheckedModeBanner: false,
              scaffoldMessengerKey: state.messengerKey,
              navigatorKey: state.navigatorKey,
              themeMode: state.themeMode,
              theme: theme(scheme(Brightness.light)),
              darkTheme: theme(scheme(Brightness.dark)),
              home: Shell(app: state, instanceServer: instanceServer),
            );
          },
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.app, this.instanceServer});
  final AppState app;
  final ServerSocket? instanceServer;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WindowListener {
  AppState get app => widget.app;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.setPreventClose(true);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowEnterFullScreen() => app.syncFullscreenState(true);

  @override
  void onWindowLeaveFullScreen() => app.syncFullscreenState(false);

  @override
  Future<void> onWindowClose() async {
    try {
      final isMaximized = await windowManager.isMaximized();
      final bounds = await windowManager.getBounds();
      await app.saveWindowGeometry(
        width: bounds.width,
        height: bounds.height,
        x: bounds.left,
        y: bounds.top,
        maximized: isMaximized,
      );
      await app.savePlaybackPositionNow();
      await widget.instanceServer?.close();
      final portFile = _instancePortFile();
      if (await portFile.exists()) {
        await portFile.delete();
      }
    } catch (_) {}
    app.dispose();
    await windowManager.destroy();
  }

  Map<ShortcutActivator, VoidCallback> _bindings(BuildContext context) => {
        const SingleActivator(LogicalKeyboardKey.space): app.togglePlay,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => app.seekBy(-5),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => app.seekBy(5),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, control: true): () =>
            app.seekBy(-60),
        const SingleActivator(LogicalKeyboardKey.arrowRight, control: true): () =>
            app.seekBy(60),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true): () =>
            app.seekBy(-60),
        const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true): () =>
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
        const SingleActivator(LogicalKeyboardKey.keyU, control: true): () =>
            showOpenUrlDialog(context, app),
        const SingleActivator(LogicalKeyboardKey.keyI, control: true): () =>
            showStatsDialog(context, app),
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
        final reduce = app.reduceMotion;
        return Scaffold(
          backgroundColor: fs ? Colors.black : cs.surface,
          body: Stack(
            children: [
              Positioned.fill(
                child: CallbackShortcuts(
            bindings: {
              for (final e in _bindings(context).entries)
                e.key: () {
                  final focused = FocusManager.instance.primaryFocus?.context?.widget;
                  if (focused is EditableText) return;
                  if (!app.showWelcome && !app.showCredits) e.value();
                },
            },
            child: Focus(
              autofocus: true,
              child: Column(
                children: [
                  AnimatedSize(
                    duration: reduce
                        ? Duration.zero
                        : const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: showMenu
                        ? XlcMenuBar(app: app)
                        : const SizedBox(width: double.infinity),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(child: PlayerPage(app: app)),
                        AnimatedContainer(
                          duration: reduce
                              ? Duration.zero
                              : const Duration(milliseconds: 320),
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
              ),
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 420),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.98, end: 1.0).animate(anim),
                      child: child,
                    ),
                  ),
                  child: app.showCredits
                      ? CreditsPage(key: const ValueKey('credits'), app: app)
                      : app.showWelcome
                          ? WelcomeOverlay(key: const ValueKey('welcome'), app: app)
                          : const SizedBox.shrink(key: ValueKey('no-welcome')),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
