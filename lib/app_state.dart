import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:media_metadata/media_metadata.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';
import 'package:vlc_player/vlc_player.dart';

import 'l10n/app_strings.dart';
import 'pages/settings_page.dart' show showUpdateDialog;
import 'services/win32_power.dart';
import 'updater.dart';
import 'utils/m3u_utils.dart';
import 'widgets/m3_widgets.dart' show ProgressStyle;

/// Paleta semilla para generar el esquema de color Material 3.
const kPalette = <(String, Color)>[
  ('Violeta', Color(0xFF6750A4)),
  ('Azul', Color(0xFF1E6CE0)),
  ('Turquesa', Color(0xFF00897B)),
  ('Verde', Color(0xFF2E7D32)),
  ('Ámbar', Color(0xFFE08A00)),
  ('Coral', Color(0xFFE5533D)),
  ('Rosa', Color(0xFFC2185B)),
];

const kMediaExtensions = <String>[
  'mp4', 'mkv', 'avi', 'webm', 'mov', 'flv', 'wmv', 'm4v', 'mpg', 'mpeg',
  'ts', 'm2ts', '3gp', 'ogv', 'mp3', 'flac', 'wav', 'ogg', 'm4a', 'aac', 'opus',
];

const kSpeeds = <double>[0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0];

const kAudioExtensions = <String>['mp3', 'flac', 'wav', 'ogg', 'm4a', 'aac', 'opus'];

bool isAudioFilePath(String path) {
  final dot = path.lastIndexOf('.');
  return dot >= 0 && kAudioExtensions.contains(path.substring(dot + 1).toLowerCase());
}

bool isNetworkUrl(String path) {
  final uri = Uri.tryParse(path.trim());
  return uri != null &&
      (uri.scheme == 'http' ||
          uri.scheme == 'https' ||
          uri.scheme == 'rtsp' ||
          uri.scheme == 'rtmp' ||
          uri.scheme == 'udp');
}

/// Convierte una fuente multimedia sin confundir URL de red con rutas locales.
Uri mediaUriForPath(String path) =>
    isNetworkUrl(path) ? Uri.parse(path) : Uri.file(path);

String fileNameOf(String path) => path.split(RegExp(r'[\\/]')).last;

String speedLabel(double r) =>
    '${r == r.roundToDouble() ? r.toStringAsFixed(0) : r}x';

IconData volumeIcon(double v) => v <= 0
    ? Icons.volume_off_rounded
    : v < 40
        ? Icons.volume_down_rounded
        : Icons.volume_up_rounded;

({List<String> items, int activeIndex}) computeReorderedPlaylist(
  List<String> source,
  int activeIndex,
  int oldIndex,
  int newIndex,
) {
  if (oldIndex < 0 || oldIndex >= source.length) {
    return (items: List<String>.of(source), activeIndex: activeIndex);
  }
  var target = newIndex;
  if (oldIndex < target) target -= 1;
  target = target.clamp(0, source.length - 1).toInt();
  if (oldIndex == target) {
    return (items: List<String>.of(source), activeIndex: activeIndex);
  }
  final items = List<String>.of(source);
  final moved = items.removeAt(oldIndex);
  items.insert(target, moved);
  var nextActive = activeIndex;
  if (activeIndex == oldIndex) {
    nextActive = target;
  } else if (oldIndex < activeIndex && target >= activeIndex) {
    nextActive = activeIndex - 1;
  } else if (oldIndex > activeIndex && target <= activeIndex) {
    nextActive = activeIndex + 1;
  }
  return (items: items, activeIndex: nextActive);
}

enum XlcRepeat { none, all, one }

enum PlaybackEngine { vlc, mpv }

extension PlaybackEngineLabel on PlaybackEngine {
  String get label => switch (this) {
    PlaybackEngine.vlc => 'VLC (libVLC)',
    PlaybackEngine.mpv => 'MPV (libmpv)',
  };
  String get description => switch (this) {
    PlaybackEngine.vlc => 'Motor predeterminado con amplia compatibilidad multimedia.',
    PlaybackEngine.mpv => 'Motor alternativo actual basado en media_kit.',
  };
}

enum PlaybackProfile { batterySaver, balanced, performance }

extension PlaybackProfileLabel on PlaybackProfile {
  String get label => switch (this) { PlaybackProfile.batterySaver => 'Ahorro', PlaybackProfile.balanced => 'Equilibrado', PlaybackProfile.performance => 'Rendimiento' };
  String get description => switch (this) { PlaybackProfile.batterySaver => 'Caché reducida y menos animaciones. No limita la calidad ni los FPS del vídeo.', PlaybackProfile.balanced => 'Configuración equilibrada para el uso diario.', PlaybackProfile.performance => 'Mayor caché para equipos con memoria disponible.' };
}

/// Mensaje en pantalla (OSD) estilo VLC.
class Osd {
  const Osd(this.id, this.icon, this.text, [this.progress]);
  final int id;
  final IconData icon;
  final String text;
  final double? progress;
}

class TrackEntry {
  const TrackEntry(this.label, this.selected, this.onTap);
  final String label;
  final bool selected;
  final VoidCallback onTap;
}

String _trackLabel(String id, String? title, String? lang) {
  if (id == 'auto') return 'Automático';
  if (id == 'no') return 'Desactivado';
  if (title != null && title.isNotEmpty && lang != null && lang.isNotEmpty) {
    return '$title ($lang)';
  }
  return title ?? lang ?? 'Pista $id';
}

/// Buffering de VLC leído de `VlcPlayerValue` (misma señal visual que MPV).
bool vlcValueBuffering(VlcPlayerValue value, {required bool hasMedia}) {
  try {
    if ((value as dynamic).isBuffering == true) return true;
  } catch (_) {}
  return hasMedia && !value.isReady;
}

/// Posición almacenada en búfer de VLC (cero si el plugin no la publica).
Duration vlcValueBuffered(VlcPlayerValue value) {
  try {
    final buffered = (value as dynamic).bufferedPosition;
    if (buffered is Duration) return buffered;
  } catch (_) {}
  return Duration.zero;
}

class AppState extends ChangeNotifier {
  AppState(this._prefs, this.systemAccent) {
    languageCode = _prefs.getString('languageCode') ?? 'system';
    themeMode = ThemeMode.values[(_prefs.getInt('themeMode') ?? 0).clamp(0, 2).toInt()];
    paletteIndex =
        (_prefs.getInt('palette') ?? 0).clamp(0, kPalette.length - 1).toInt();
    useSystemAccent = _prefs.getBool('systemAccent') ?? true;
    showPlaylist = _prefs.getBool('showPlaylist') ?? false;
    musicDynamicBackground = _prefs.getBool('musicDynamicBackground') ?? true;
    musicShowMetadata = _prefs.getBool('musicShowMetadata') ?? true;
    musicAnimations = _prefs.getBool('musicAnimations') ?? true;
    libraryEnabled = _prefs.getBool('libraryEnabled') ?? true;
    recursiveFolderScan = _prefs.getBool('recursiveFolderScan') ?? true;
    scanWholeComputer = _prefs.getBool('scanWholeComputer') ?? false;
    rememberPlaylist = _prefs.getBool('rememberPlaylist') ?? true;
    resumePlayback = _prefs.getBool('resumePlayback') ?? false;
    alwaysOnTop = _prefs.getBool('alwaysOnTop') ?? false;
    autoUpdate = _prefs.getBool('autoUpdate') ?? true;
    onboarded = _prefs.getBool('onboarded') ?? false;
    showWelcome = !onboarded;
    showCredits = !(_prefs.getBool('creditsSeen') ?? false);
    separateSeek = _prefs.getBool('separateSeek') ?? true;
    floatingBar = _prefs.getBool('floatingBar') ?? true;
    compactBars = _prefs.getBool('compactBars') ?? false;
    progressStyle = ProgressStyle.values[
        (_prefs.getInt('progressStyle') ?? ProgressStyle.wave.index)
            .clamp(0, ProgressStyle.values.length - 1)
            .toInt()];
    subtitleFontSize = (_prefs.getDouble('subtitleFontSize') ?? 24).clamp(14.0, 40.0).toDouble();
    audioPitch = (_prefs.getDouble('audioPitch') ?? 1.0).clamp(0.5, 2.0).toDouble();
    audioDelayMs = (_prefs.getDouble('audioDelayMs') ?? 0.0).clamp(-5000.0, 5000.0).toDouble();
    subtitleDelayMs = (_prefs.getDouble('subtitleDelayMs') ?? 0.0).clamp(-5000.0, 5000.0).toDouble();
    subtitleTextColor = _prefs.getInt('subtitleTextColor') ?? 0xFFFFFFFF;
    subtitleBackgroundColor = _prefs.getInt('subtitleBackgroundColor') ?? 0xAA000000;
    fit = switch (_prefs.getString('fit')) {
      'contain' => BoxFit.contain,
      'fill' => BoxFit.fill,
      _ => BoxFit.cover,
    };
    recents = List.of(_prefs.getStringList('recents') ?? const []);
    final rawTs = _prefs.getString('recentTimestamps');
    if (rawTs != null) {
      try {
        final decoded = jsonDecode(rawTs);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is int) recentTimestamps[entry.key] = entry.value as int;
          }
        }
      } catch (_) {}
    }
    eqPreset = _prefs.getString('eqPreset') ?? 'Plano';
    final savedEq = _prefs.getStringList('eqBands');
    if (savedEq != null && savedEq.length == 10) {
      eqBands = savedEq.map((e) => double.tryParse(e) ?? 0.0).toList();
    } else {
      eqBands = List<double>.of(kEqPresets[eqPreset] ?? kEqPresets['Plano']!);
    }
    performanceProfile = PlaybackProfile.values[(_prefs.getInt('performanceProfile') ?? PlaybackProfile.balanced.index).clamp(0, PlaybackProfile.values.length - 1).toInt()];
    playbackEngine = PlaybackEngine.values[(_prefs.getInt('playbackEngine') ?? PlaybackEngine.vlc.index).clamp(0, PlaybackEngine.values.length - 1).toInt()];
    _cacheSize = switch (performanceProfile) { PlaybackProfile.batterySaver => 16 * 1024 * 1024, PlaybackProfile.balanced => 32 * 1024 * 1024, PlaybackProfile.performance => 64 * 1024 * 1024 };
    _prefs.remove('startBothEngines'); // Elimina la preferencia obsoleta: ahora solo arranca el motor elegido.
    volume = (_prefs.getDouble('volume') ?? 100).clamp(0.0, 200.0).toDouble();
    if (playbackEngine == PlaybackEngine.mpv) {
      _initializeMpv();
    } else {
      _initializeVlc();
    }
  }

  final SharedPreferences _prefs;
  late String languageCode;
  Player? _player;
  VideoController? _controller;
  VlcPlayerController? _vlcController;
  late final int _cacheSize;
  // Exclusividad de motores: solo el motor ACTIVO puede crearse. Si algo pide
  // el controlador del motor apagado es un error de programación, y falla en
  // voz alta en vez de encender el otro motor en silencio.
  Player get player {
    if (isVlcEngine) throw StateError('MPV está apagado: VLC es el motor activo.');
    _initializeMpv();
    return _player!;
  }
  VideoController get controller {
    if (isVlcEngine) throw StateError('MPV está apagado: VLC es el motor activo.');
    _initializeMpv();
    return _controller!;
  }
  VlcPlayerController get vlcController {
    if (!isVlcEngine) throw StateError('VLC está apagado: MPV es el motor activo.');
    _initializeVlc();
    return _vlcController!;
  }
  late PlaybackEngine playbackEngine;
  /// true mientras se apaga un motor y se enciende el otro (la UI muestra negro).
  bool switchingEngine = false;
  /// Velocidad actual, igual para ambos motores y sin encender ninguno.
  double get currentRate => isVlcEngine
      ? (_vlcController?.value.playbackSpeed ?? 1.0)
      : (_player?.state.rate ?? 1.0);
  Object? _vlcAudioSelected;
  Object? _vlcSubtitleSelected;
  bool get isVlcEngine => playbackEngine == PlaybackEngine.vlc;
  bool get isVlcInitialized => _vlcController != null;
  bool get isMpvInitialized => _player != null && _controller != null;

  /// Estado de inicialización de cada motor sin forzar su creación.
  String engineRuntimeStatus(PlaybackEngine engine) {
    final selected = playbackEngine == engine;
    final initialized = engine == PlaybackEngine.vlc
        ? isVlcInitialized
        : isMpvInitialized;
    // El motor elegido es el motor activo aunque su controlador de vídeo
    // todavía esté terminando de inicializarse (por ejemplo, al cambiar desde VLC).
    if (selected) return 'Activo';
    if (initialized) return 'Encendido · en espera';
    return 'Apagado';
  }
  final List<VlcTrackDescription> _vlcAudioTracks = [];
  final List<VlcTrackDescription> _vlcSubtitleTracks = [];
  int _vlcTrackRequestId = 0;
  bool _vlcVolumeInitialized = false;
  String? _vlcTrackPath;
  final _subs = <StreamSubscription>[];

  final messengerKey = GlobalKey<ScaffoldMessengerState>();
  final navigatorKey = GlobalKey<NavigatorState>();
  final updater = Updater();

  /// Color de acento de Windows (leído antes del primer frame).
  final Color? systemAccent;
  late bool autoUpdate;
  late PlaybackProfile performanceProfile;
  bool get reduceMotion => performanceProfile == PlaybackProfile.batterySaver;
  late bool recursiveFolderScan;
  late bool rememberPlaylist;
  late bool resumePlayback;
  int _lastPositionSaveBucket = -1;

  // Asistente de bienvenida
  late bool onboarded;
  late bool showWelcome;
  late bool showCredits;

  late ThemeMode themeMode;
  late int paletteIndex;
  late bool useSystemAccent;
  late List<String> recents;
  final Map<String, int> recentTimestamps = {};

  // Funciones avanzadas de reproducción
  bool pipMode = false;
  Rect? _prePipBounds;
  bool _prePipAlwaysOnTop = false;
  bool _prePipMinimal = false;
  Duration? loopA;
  Duration? loopB;
  int videoRotation = 0;
  bool videoFlipH = false;
  double audioDelayMs = 0;
  double subtitleDelayMs = 0;
  late List<double> eqBands;
  late String eqPreset;
  Timer? _sleepTimer;
  Duration? sleepRemaining;
  bool sleepAfterCurrent = false;

  AppStrings get strings => AppStrings.of(languageCode);

  // Lista de reproducción (fuente de verdad: el propio reproductor)
  List<String> playlist = [];
  int index = 0;
  String? currentPath;
  bool playing = false;
  bool isOpening = false;
  bool _stopped = false;
  int _openRequestId = 0;
  Future<void> _playerQueue = Future<void>.value();

  // Interfaz
  bool showPlaylist = false;
  late bool musicDynamicBackground;
  late bool musicShowMetadata;
  late bool musicAnimations;
  Metadata? musicMetadata;
  String? _musicMetadataPath;
  int _musicMetadataRequest = 0;
  late bool libraryEnabled;
  late bool scanWholeComputer;
  late bool separateSeek;

  /// true: barra flotante sobre el video; false: barra fija bajo el video.
  late bool floatingBar;

  /// Barras superior e inferior más bajas (más área para el video).
  late bool compactBars;

  /// Estilo visual de la barra de progreso (persistente).
  late ProgressStyle progressStyle;
  bool minimal = false;
  bool fullscreen = false;
  bool fullscreenTransition = false;
  bool alwaysOnTop = false;
  /// Por defecto el video rellena la ventana (sin franjas negras).
  late BoxFit fit;
  late double subtitleFontSize;
  late double audioPitch;
  late int subtitleTextColor;
  late int subtitleBackgroundColor;
  XlcRepeat repeat = XlcRepeat.none;
  bool shuffle = false;
  List<String>? _preShufflePlaylist;
  double volume = 100;
  double _lastVolume = 100;

  // OSD
  final osd = ValueNotifier<Osd?>(null);
  final bump = ValueNotifier<Osd?>(null);
  Timer? _osdTimer;
  Timer? _bumpTimer;
  int _osdId = 0;

  Color get seed => (useSystemAccent && systemAccent != null)
      ? systemAccent!
      : kPalette[paletteIndex].$2;
  bool get hasMedia => currentPath != null;
  bool get isAudio => currentPath != null && isAudioFilePath(currentPath!);

  String? _lastWindowTitle;
  void _setWindowTitle(String? path) {
    final title = path == null ? 'XLC M3 Player' : '${fileNameOf(path)} - XLC M3 Player';
    if (_lastWindowTitle == title) return;
    _lastWindowTitle = title;
    windowManager.setTitle(title);
  }

  Future<void> _loadMusicMetadata() async {
    final path = currentPath;
    if (path == _musicMetadataPath) return;
    _musicMetadataPath = path;
    final request = ++_musicMetadataRequest;
    musicMetadata = null;
    if (path == null || !isAudioFilePath(path)) {
      notifyListeners();
      return;
    }
    try {
      final metadata = await MediaMetadata.read(path);
      if (request != _musicMetadataRequest || currentPath != path) return;
      musicMetadata = metadata;
    } catch (_) {
      if (request != _musicMetadataRequest || currentPath != path) return;
      musicMetadata = null;
    }
    notifyListeners();
  }

  void _initializeMpv() {
    if (_player != null) return;
    final instance = Player(configuration: PlayerConfiguration(pitch: true, bufferSize: _cacheSize));
    _player = instance;
    _controller = VideoController(instance);
    instance.setVolume(volume);
    instance.setPitch(audioPitch);
    _subs.addAll([
      instance.stream.playlist.listen((value) { if (!isVlcEngine) _onPlaylist(value); }),
      instance.stream.playing.listen((v) {
        if (isVlcEngine) return;
        playing = v;
        setKeepAwake(active: v, keepDisplay: !isAudio);
        if (!v) { _lastPositionSaveBucket = -1; _savePlaybackPosition(instance.state.position, force: true); }
        notifyListeners();
      }),
      instance.stream.tracks.listen((_) { if (!isVlcEngine) notifyListeners(); }),
      instance.stream.track.listen((_) { if (!isVlcEngine) notifyListeners(); }),
      instance.stream.videoParams.listen((_) { if (!isVlcEngine) notifyListeners(); }),
      instance.stream.audioParams.listen((_) { if (!isVlcEngine) notifyListeners(); }),
      instance.stream.audioBitrate.listen((_) { if (!isVlcEngine) notifyListeners(); }),
      instance.stream.rate.listen((_) { if (!isVlcEngine) notifyListeners(); }),
      instance.stream.pitch.listen((_) { if (!isVlcEngine) notifyListeners(); }),
      instance.stream.position.listen((position) {
        if (!isVlcEngine) {
          _savePlaybackPosition(position);
          _checkAbLoop(position);
        }
      }),
      instance.stream.error.listen((message) { if (!isVlcEngine) toast('Error de reproducción: $message'); }),
    ]);
  }

  void _initializeVlc() {
    if (_vlcController != null) return;
    _vlcController = VlcPlayerController(eventThrottleInterval: const Duration(milliseconds: 200));
    _vlcController!.addListener(_onVlcChanged);
  }

  void _disposeMpv() {
    for (final subscription in _subs) {
      subscription.cancel();
    }
    _subs.clear();
    _player?.dispose();
    _player = null;
    _controller = null;
  }

  void _disposeVlc() {
    final instance = _vlcController;
    if (instance == null) return;
    instance.removeListener(_onVlcChanged);
    instance.dispose();
    _vlcController = null;
    _vlcVolumeInitialized = false;
    _vlcTrackPath = null;
    _vlcTrackRequestId++;
    _vlcAudioTracks.clear();
    _vlcSubtitleTracks.clear();
  }

  void _onVlcChanged() {
    final controller = _vlcController;
    if (!isVlcEngine || controller == null) return;
    final value = controller.value;
    final wasPlaying = playing;
    playing = value.isPlaying;
    setKeepAwake(active: playing, keepDisplay: !isAudio);
    // Guardar forzosamente solo al pasar de reproducción a pausa/detención.
    // El listener de VLC también se dispara periódicamente mientras está pausado.
    if (wasPlaying && !playing) {
      _lastPositionSaveBucket = -1;
      _savePlaybackPosition(value.position, force: true);
    }
    final sources = controller.playlist;
    if (sources.isNotEmpty && !_stopped) {
      final previousPath = currentPath;
      playlist = sources.map((source) => source.uri.scheme == 'file' ? source.uri.toFilePath() : source.uri.toString()).toList();
      index = (controller.playlistIndex ?? index).clamp(0, playlist.length - 1).toInt();
      currentPath = playlist[index];
      if (previousPath != null && previousPath != currentPath) {
        loopA = null;
        loopB = null;
        if (sleepAfterCurrent) {
          sleepAfterCurrent = false;
          vlcController.pause();
          showOsd(Icons.bedtime_rounded, 'Temporizador completado');
        }
      }
      if (_musicMetadataPath != currentPath) _loadMusicMetadata();
      _setWindowTitle(currentPath);
      if (value.isReady && controller.isAttached && !_vlcVolumeInitialized) {
        _vlcVolumeInitialized = true;
        controller.setVolume((_prefs.getDouble('volume') ?? 100).round());
        _applyVlcSubtitleStyle();
      }
      if (value.isReady && _vlcTrackPath != currentPath) _refreshVlcTracks();
      _savePlaybackPosition(value.position);
      _checkAbLoop(value.position);
    }
    notifyListeners();
  }

  /// Aplica en VLC el tamaño y los colores de subtítulos con lo que exponga
  /// `vlc_player`; si una función no existe en esta versión se ignora sin error.
  void _applyVlcSubtitleStyle() {
    final controller = _vlcController;
    if (!isVlcEngine || controller == null) return;
    final dynamic c = controller;
    void tryCall(dynamic Function() call) {
      Future<dynamic>.sync(call).catchError((Object _) => null);
    }
    tryCall(() => c.setSubtitleScale(subtitleFontSize / 24.0));
    tryCall(() => c.setSubtitleColor(subtitleTextColor));
    tryCall(() => c.setSubtitleBackgroundColor(subtitleBackgroundColor));
  }

  Future<void> _refreshVlcTracks() async {
    if (!vlcController.isAttached || currentPath == null) return;
    final path = currentPath!;
    final requestId = ++_vlcTrackRequestId;
    _vlcAudioTracks.clear();
    _vlcSubtitleTracks.clear();
    _vlcTrackPath = path;
    notifyListeners();
    try {
      final audio = await vlcController.getAudioTracks();
      if (requestId != _vlcTrackRequestId || currentPath != path || !isVlcEngine) return;
      final subtitles = await vlcController.getSubtitleTracks();
      if (requestId != _vlcTrackRequestId || currentPath != path || !isVlcEngine) return;
      _vlcAudioTracks..clear()..addAll(audio);
      _vlcSubtitleTracks..clear()..addAll(subtitles);
      _applyVlcSubtitleStyle();
      notifyListeners();
    } catch (_) {
      // Algunos formatos no publican metadatos de pistas.
    } finally {
      if (requestId == _vlcTrackRequestId) {
        notifyListeners();
      }
    }
  }

  Future<void> setPlaybackEngine(PlaybackEngine value) {
    final requestAtCall = _openRequestId;
    return _enqueuePlayerOperation(() async {
      if (playbackEngine == value || requestAtCall != _openRequestId) return;
      final previousEngine = playbackEngine;
      final path = currentPath;
      final paths = List<String>.of(playlist);
      final selectedIndex = index.clamp(0, paths.isEmpty ? 0 : paths.length - 1).toInt();
      final wasPlaying = playing;
      final rate = currentRate;
      final position = previousEngine == PlaybackEngine.vlc
          ? (_vlcController?.value.position ?? Duration.zero)
          : (_player?.state.position ?? Duration.zero);
      final hasMedia = path != null && paths.isNotEmpty;

      void turnOff(PlaybackEngine engine) {
        if (engine == PlaybackEngine.vlc) { _disposeVlc(); } else { _disposeMpv(); }
      }
      void turnOn(PlaybackEngine engine) {
        if (engine == PlaybackEngine.vlc) { _initializeVlc(); } else { _initializeMpv(); }
      }

      // 1) Pausar y retirar el widget de vídeo del motor actual.
      switchingEngine = true;
      isOpening = hasMedia;
      notifyListeners();
      try {
        if (previousEngine == PlaybackEngine.vlc) {
          await _vlcController?.pause();
        } else {
          await _player?.pause();
        }
      } catch (_) {}
      await WidgetsBinding.instance.endOfFrame;

      // 2) APAGAR el motor anterior y, sin ningún hueco, ENCENDER el nuevo.
      //    Nunca hay dos motores vivos a la vez.
      turnOff(previousEngine);
      playbackEngine = value;
      _vlcTrackRequestId++;
      _vlcTrackPath = null;
      _vlcAudioTracks.clear();
      _vlcSubtitleTracks.clear();
      _vlcAudioSelected = null;
      _vlcSubtitleSelected = null;
      turnOn(value);
      switchingEngine = false;
      await _prefs.setInt('playbackEngine', value.index);
      notifyListeners();

      if (!hasMedia) {
        isOpening = false;
        notifyListeners();
        toast('Motor: ${value.label}');
        return;
      }

      // 3) Restaurar la sesión en el motor nuevo.
      try {
        await WidgetsBinding.instance.endOfFrame; // deja montar el widget nuevo
        if (requestAtCall != _openRequestId) return;
        await _restoreSession(
          engine: value, paths: paths, selectedIndex: selectedIndex,
          position: position, rate: rate, play: wasPlaying, path: path,
        );
        toast('Motor cambiado a ${value.label}');
      } catch (error) {
        // Volver al motor anterior: apagar el nuevo y encender el viejo.
        turnOff(value);
        playbackEngine = previousEngine;
        turnOn(previousEngine);
        await _prefs.setInt('playbackEngine', previousEngine.index);
        notifyListeners();
        try {
          await WidgetsBinding.instance.endOfFrame;
          await _restoreSession(
            engine: previousEngine, paths: paths, selectedIndex: selectedIndex,
            position: position, rate: rate, play: wasPlaying, path: path,
          );
        } catch (restoreError) {
          currentPath = null;
          playing = false;
          toast('Falló el cambio de motor y no se pudo restaurar la reproducción: $restoreError');
        }
        toast('No se pudo cambiar el motor: $error');
      } finally {
        switchingEngine = false;
        isOpening = false;
        notifyListeners();
      }
    });
  }

  /// Carga lista, posición, volumen y velocidad en el motor que está activo.
  Future<void> _restoreSession({
    required PlaybackEngine engine,
    required List<String> paths,
    required int selectedIndex,
    required Duration position,
    required double rate,
    required bool play,
    required String path,
  }) async {
    if (engine == PlaybackEngine.vlc) {
      await vlcController.setPlaylist(
        paths.asMap().entries.map((entry) => VlcMediaSource(
          uri: mediaUriForPath(entry.value),
          startPosition: entry.key == selectedIndex ? position : Duration.zero,
        )).toList(),
        initialIndex: selectedIndex,
        autoPlay: false,
        autoAdvance: true,
        loopMode: switch (repeat) {
          XlcRepeat.none => VlcPlaylistLoopMode.none,
          XlcRepeat.all => VlcPlaylistLoopMode.loopAll,
          XlcRepeat.one => VlcPlaylistLoopMode.loopOne,
        },
      );
      if (!isAudioFilePath(path) &&
          !await _waitForVideoSurfaceReady(path: path, requestId: _openRequestId)) {
        throw TimeoutException('La salida de vídeo VLC no se inicializó a tiempo');
      }
      await vlcController.setVolume(volume.round());
      await vlcController.setPlaybackSpeed(rate);
      _applyVlcSubtitleStyle();
      if (shuffle) await vlcController.shufflePlaylist();
      if (play) await vlcController.play();
    } else {
      if (!isAudioFilePath(path) &&
          !await _waitForVideoSurfaceReady(path: path, requestId: _openRequestId)) {
        throw TimeoutException('La textura de vídeo MPV no se inicializó a tiempo');
      }
      await player.open(
        Playlist(paths.map((item) => Media(item)).toList(), index: selectedIndex),
        play: play,
      );
      await player.setVolume(volume);
      await player.setPitch(audioPitch);
      await player.setRate(rate);
      await player.setPlaylistMode(switch (repeat) {
        XlcRepeat.none => PlaylistMode.none,
        XlcRepeat.all => PlaylistMode.loop,
        XlcRepeat.one => PlaylistMode.single,
      });
      await player.setShuffle(shuffle);
      if (position > Duration.zero) await player.seek(position);
    }
    await _applyPlaybackDelays();
  }

  // ───────────────────────── Utilidades de interfaz ─────────────────────────

  void toast(String msg) {
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void showOsd(IconData icon, String text, {double? progress}) {
    osd.value = Osd(++_osdId, icon, text, progress);
    _osdTimer?.cancel();
    _osdTimer = Timer(const Duration(milliseconds: 1300), () => osd.value = null);
  }

  void showBump(IconData icon) {
    bump.value = Osd(++_osdId, icon, '');
    _bumpTimer?.cancel();
    _bumpTimer = Timer(const Duration(milliseconds: 700), () => bump.value = null);
  }

  // ───────────────────────── Lista de reproducción ─────────────────────────

  void _onPlaylist(Playlist pl) {
    if (isVlcEngine || (_stopped && pl.medias.isEmpty)) return;
    final previousPath = currentPath;
    playlist = pl.medias.map((m) => m.uri).toList();
    index = pl.index;
    if (playlist.isEmpty) {
      currentPath = null;
      _setWindowTitle(null);
    } else {
      currentPath = playlist[index.clamp(0, playlist.length - 1).toInt()];
      _setWindowTitle(currentPath);
    }
    if (previousPath != currentPath) {
      _lastPositionSaveBucket = -1;
      _loadMusicMetadata();
    }
    if (rememberPlaylist) {
      _prefs.setStringList('savedPlaylist', playlist);
      _prefs.setInt('savedPlaylistIndex', index);
    }
    notifyListeners();
  }

  bool _isMedia(String path) {
    final i = path.lastIndexOf('.');
    return i >= 0 && kMediaExtensions.contains(path.substring(i + 1).toLowerCase());
  }

  void _addRecents(Iterable<String> paths) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final path in paths) {
      recents
        ..remove(path)
        ..insert(0, path);
      recentTimestamps[path] = now;
    }
    if (recents.length > 30) {
      final removed = recents.sublist(30);
      recents.removeRange(30, recents.length);
      for (final r in removed) {
        recentTimestamps.remove(r);
      }
    }
    _prefs.setStringList('recents', recents);
    _prefs.setString('recentTimestamps', jsonEncode(recentTimestamps));
  }

  Future<void> pickAndOpen() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: kMediaExtensions,
    );
    final paths = files.map((f) => f.path).whereType<String>().toList();
    if (paths.isNotEmpty) await openFiles(paths);
  }

  Future<void> pickAndAdd() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: kMediaExtensions,
    );
    final paths = files.map((f) => f.path).whereType<String>().toList();
    if (paths.isNotEmpty) await openFiles(paths, append: true);
  }

  Future<List<String>> _scanFolder() async {
    final selectedDirectory = await FilePicker.pickDirectory();
    final dir = selectedDirectory?.toFilePath();
    if (dir == null || dir.isEmpty) return [];
    final files = <String>[];
    try {
      await for (final entity in Directory(dir).list(
        recursive: recursiveFolderScan,
        followLinks: false,
      )) {
        if (entity is File && _isMedia(entity.path)) files.add(entity.path);
      }
    } on FileSystemException catch (e) {
      toast('No se pudo explorar la carpeta: ${e.message}');
      return [];
    }
    files.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (files.isEmpty) toast('No hay videos ni audios en esa carpeta');
    return files;
  }

  Future<void> pickFolderAndOpen() async {
    final files = await _scanFolder();
    if (files.isNotEmpty) await openFiles(files);
  }

  Future<void> pickFolderAndAdd() async {
    final files = await _scanFolder();
    if (files.isNotEmpty) await openFiles(files, append: true);
  }

  Future<void> openFile(String path) => openFiles([path]);

  Future<void> _enqueuePlayerOperation(Future<void> Function() action) async {
    final previous = _playerQueue;
    final completed = Completer<void>();
    _playerQueue = completed.future;
    try {
      try {
        await previous;
      } catch (_) {
        // Un error previo no debe bloquear la cola multimedia.
      }
      await action();
    } finally {
      completed.complete();
    }
  }

  /// Espera a que el widget de vídeo haya montado la salida nativa real.
  /// No usa temporizadores: VLC informa mediante isAttached y MPV mediante
  /// el ID de textura registrado en Flutter.
  Future<bool> _waitForVideoSurfaceReady({
    required String path,
    required int requestId,
  }) async {
    bool isCurrent() => requestId == _openRequestId && currentPath == path;
    bool isReady() =>
        isVlcEngine ? vlcController.isAttached : controller.id.value != null;

    if (!isCurrent()) return false;
    await WidgetsBinding.instance.endOfFrame;
    if (!isCurrent()) return false;
    if (isReady()) return true;

    final ready = Completer<void>();
    void check() {
      if (!ready.isCompleted && (!isCurrent() || isReady())) {
        ready.complete();
      }
    }

    addListener(check);
    if (isVlcEngine) {
      vlcController.addListener(check);
    } else {
      controller.id.addListener(check);
    }
    try {
      check();
      // Una superficie nativa que no llega a adjuntarse no debe dejar
      // bloqueada la cola de apertura indefinidamente.
      await ready.future.timeout(
        isVlcEngine ? const Duration(seconds: 30) : const Duration(seconds: 12),
        onTimeout: () {},
      );
      return isCurrent() && isReady();
    } finally {
      removeListener(check);
      if (isVlcEngine) {
        vlcController.removeListener(check);
      } else {
        controller.id.removeListener(check);
      }
    }
  }

  Future<void> openFiles(List<String> paths, {bool append = false}) async {
    if (paths.isEmpty) return;
    final shouldAppend = append && playlist.isNotEmpty && !_stopped;
    final requestId = shouldAppend ? _openRequestId : ++_openRequestId;

    final existence = await Future.wait(paths.map((path) async {
      if (isNetworkUrl(path)) return true;
      return File(path).exists();
    }));
    if (!shouldAppend && requestId != _openRequestId) return;
    final validPaths = <String>[
      for (var i = 0; i < paths.length; i++)
        if (existence[i]) paths[i],
    ];
    if (validPaths.isEmpty) {
      toast('No se encontraron archivos válidos para reproducir');
      return;
    }
    if (validPaths.length != paths.length) {
      toast('Se omitieron ${paths.length - validPaths.length} archivos que ya no existen');
    }

    _addRecents(validPaths);
    if (shouldAppend) {
      try {
        await _enqueuePlayerOperation(() async {
          if (isVlcEngine) {
            for (final path in validPaths) {
              await vlcController.addToPlaylist(VlcMediaSource(
                  uri: isNetworkUrl(path) ? Uri.parse(path) : Uri.file(path)));
            }
          } else {
            for (final path in validPaths) {
              await player.add(Media(path));
            }
          }
        });
        toast(validPaths.length == 1
            ? 'Agregado a la lista'
            : '${validPaths.length} elementos agregados a la lista');
      } catch (error) {
        toast('No se pudieron agregar los archivos: $error');
      }
      notifyListeners();
      return;
    }

    _stopped = false;
    playlist = List.of(validPaths);
    index = 0;
    currentPath = validPaths.first;
    isOpening = true;
    _lastPositionSaveBucket = -1;
    notifyListeners();

    try {
      await _enqueuePlayerOperation(() async {
        if (requestId != _openRequestId) return;
        if (rememberPlaylist) {
          await _prefs.setStringList('savedPlaylist', playlist);
          await _prefs.setInt('savedPlaylistIndex', index);
        }
        if (requestId != _openRequestId) return;
        // MPV puede esperar a que Flutter registre la textura antes de abrir.
        // VLC sigue el orden inverso: setPlaylist inicializa la salida nativa,
        // luego esperamos a que se adjunte y finalmente iniciamos la reproducción.
        if (isVlcEngine) {
          // currentPath ya está publicado, pero el siguiente frame es el que
          // monta VlcPlayer dentro de AnimatedSwitcher.
          await WidgetsBinding.instance.endOfFrame;
          if (requestId != _openRequestId) return;
          final isAudio = isAudioFilePath(validPaths.first);
          await vlcController.setPlaylist(
            validPaths
                .map((path) => VlcMediaSource(
                    uri: isNetworkUrl(path) ? Uri.parse(path) : Uri.file(path)))
                .toList(),
            autoPlay: isAudio, autoAdvance: true,
          );
          if (!isAudio &&
              !await _waitForVideoSurfaceReady(
                path: validPaths.first,
                requestId: requestId,
              )) {
            throw TimeoutException('VLC no pudo adjuntar la salida de vídeo en 30 segundos. La inicialización nativa no terminó a tiempo.');
          }
          if (requestId != _openRequestId) return;
          if (!isAudio) await vlcController.play();
        } else {
          if (!isAudioFilePath(validPaths.first) &&
              !await _waitForVideoSurfaceReady(
                path: validPaths.first,
                requestId: requestId,
              )) {
            throw TimeoutException('MPV no pudo inicializar la textura de vídeo en 12 segundos');
          }
          if (requestId != _openRequestId) return;
          await player.open(Playlist(validPaths.map((path) => Media(path)).toList()));
        }
        await _applyPlaybackDelays();
      });
    } catch (error) {
      if (requestId == _openRequestId) {
        currentPath = null;
        isOpening = false;
        toast('No se pudo abrir el archivo: $error');
        notifyListeners();
      }
    } finally {
      if (requestId == _openRequestId) {
        isOpening = false;
        notifyListeners();
      }
    }
  }

  Future<void> _playIndexNow(int i) async {
    if (i < 0 || i >= playlist.length) return;
    if (isVlcEngine) {
      if (_stopped || !vlcController.isAttached) {
        _stopped = false;
        await vlcController.setPlaylist(
          playlist.map((path) => VlcMediaSource(uri: mediaUriForPath(path))).toList(),
          initialIndex: i, autoPlay: true, autoAdvance: true,
        );
      } else {
        await vlcController.jumpTo(i);
      }
    } else if (_stopped || player.state.playlist.medias.isEmpty) {
      _stopped = false;
      await player.open(Playlist(playlist.map((e) => Media(e)).toList(), index: i));
    } else {
      await player.jump(i);
    }
  }

  Future<void> playIndex(int i) => _enqueuePlayerOperation(() => _playIndexNow(i));

  Future<void> removeFromPlaylist(int i) => _enqueuePlayerOperation(() async {
    if (i < 0 || i >= playlist.length) return;
    if (_stopped) {
      playlist.removeAt(i);
      if (rememberPlaylist) await _prefs.setStringList('savedPlaylist', playlist);
      notifyListeners();
      return;
    }
    if (isVlcEngine) {
      await vlcController.removeFromPlaylistAt(i);
    } else {
      await player.remove(i);
    }
    if (rememberPlaylist) await _prefs.setStringList('savedPlaylist', playlist);
  });

  Future<void> reorderPlaylist(int oldIndex, int newIndex) =>
      _enqueuePlayerOperation(() async {
        final result = computeReorderedPlaylist(playlist, index, oldIndex, newIndex);
        if (result.items.length != playlist.length) return;
        var target = newIndex;
        if (oldIndex < target) target -= 1;
        target = target.clamp(0, playlist.length - 1).toInt();
        if (oldIndex == target) return;

        if (_stopped || currentPath == null) {
          playlist = result.items;
          index = result.activeIndex;
          if (rememberPlaylist) {
            await _prefs.setStringList('savedPlaylist', playlist);
            await _prefs.setInt('savedPlaylistIndex', index);
          }
          notifyListeners();
          return;
        }
        if (isVlcEngine) {
          final position = vlcController.value.position;
          final wasPlaying = playing;
          playlist = result.items;
          index = result.activeIndex;
          await vlcController.setPlaylist(
            playlist.asMap().entries.map((entry) => VlcMediaSource(
              uri: mediaUriForPath(entry.value),
              startPosition: entry.key == index ? position : Duration.zero,
            )).toList(),
            initialIndex: index,
            autoPlay: wasPlaying,
            autoAdvance: true,
            loopMode: switch (repeat) {
              XlcRepeat.none => VlcPlaylistLoopMode.none,
              XlcRepeat.all => VlcPlaylistLoopMode.loopAll,
              XlcRepeat.one => VlcPlaylistLoopMode.loopOne,
            },
          );
        } else {
          await player.move(oldIndex, target);
        }
        if (rememberPlaylist) {
          await _prefs.setStringList('savedPlaylist', playlist);
          await _prefs.setInt('savedPlaylistIndex', index);
        }
        notifyListeners();
      });

  Future<void> clearPlaylist() => _enqueuePlayerOperation(() async {
    _stopped = true;
    if (isVlcEngine) {
      await vlcController.stop();
      await vlcController.clearPlaylist();
    } else {
      await player.stop();
    }
    playlist = [];
    index = 0;
    currentPath = null;
    _setWindowTitle(null);
    await _prefs.remove('savedPlaylist');
    await _prefs.remove('savedPlaylistIndex');
    await _prefs.remove('lastPlaybackPath');
    await _prefs.remove('lastPositionMs');
    notifyListeners();
  });

  Future<void> removeRecent(String path) async {
    recents.remove(path);
    recentTimestamps.remove(path);
    await _prefs.setStringList('recents', recents);
    await _prefs.setString('recentTimestamps', jsonEncode(recentTimestamps));
    notifyListeners();
  }

  Future<void> clearRecents() async {
    recents.clear();
    recentTimestamps.clear();
    await _prefs.setStringList('recents', recents);
    await _prefs.remove('recentTimestamps');
    notifyListeners();
  }

  // ───────────────────────── Transporte ─────────────────────────

  Future<void> togglePlay() async {
    if (currentPath == null) {
      if (playlist.isNotEmpty) {
        await playIndex(index);
      } else {
        await pickAndOpen();
      }
      return;
    }
    final was = playing;
    if (isVlcEngine) {
      if (was) { await vlcController.pause(); } else { await vlcController.play(); }
    } else {
      await player.playOrPause();
    }
    showBump(was ? Icons.pause_rounded : Icons.play_arrow_rounded);
  }

  Future<void> stop() => _enqueuePlayerOperation(() async {
    if (currentPath == null) return;
    _stopped = true;
    if (isVlcEngine) { await vlcController.stop(); } else { await player.stop(); }
    currentPath = null;
    _loadMusicMetadata();
    await _prefs.remove('lastPlaybackPath');
    await _prefs.remove('lastPositionMs');
    _setWindowTitle(null);
    showOsd(Icons.stop_rounded, 'Detenido');
    notifyListeners();
  });

  Future<void> next() => _enqueuePlayerOperation(() async {
    if (playlist.isEmpty) return;
    if (currentPath == null) { await _playIndexNow(index); return; }
    if (isVlcEngine) { await vlcController.next(); } else { await player.next(); }
    showOsd(Icons.skip_next_rounded, 'Siguiente');
  });

  Future<void> previous() => _enqueuePlayerOperation(() async {
    if (playlist.isEmpty) return;
    if (currentPath == null) { await _playIndexNow(index); return; }
    final position = isVlcEngine ? vlcController.value.position : player.state.position;
    if (position > const Duration(seconds: 3)) {
      if (isVlcEngine) { await vlcController.seekTo(Duration.zero); } else { await player.seek(Duration.zero); }
      showOsd(Icons.skip_previous_rounded, 'Inicio');
    } else {
      if (isVlcEngine) { await vlcController.previous(); } else { await player.previous(); }
      showOsd(Icons.skip_previous_rounded, 'Anterior');
    }
  });

  void seekBy(int seconds) {
    final max = isVlcEngine ? vlcController.value.duration : player.state.duration;
    var target = (isVlcEngine ? vlcController.value.position : player.state.position) + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (max > Duration.zero && target > max) target = max;
    if (isVlcEngine) { vlcController.seekTo(target); } else { player.seek(target); }
    final abs = seconds.abs();
    final label = abs >= 60 ? '${abs ~/ 60} min' : '$abs s';
    showOsd(
      seconds > 0 ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded,
      '${seconds > 0 ? '+' : '-'}$label',
    );
  }

  Future<void> seekTo(Duration position) => _enqueuePlayerOperation(() async {
    if (currentPath == null) return;
    if (isVlcEngine) { await vlcController.seekTo(position); } else { await player.seek(position); }
  });

  // ───────────────────────── Volumen / velocidad ─────────────────────────

  void setVolume(double v) {
    final value = v.clamp(0.0, 200.0).toDouble();
    // Mantener un único valor observable para ambos motores evita que el
    // slider vuelva al valor anterior al terminar el gesto de arrastre.
    volume = value;
    if (isVlcEngine) {
      if (vlcController.isAttached) vlcController.setVolume(value.round());
    } else {
      player.setVolume(value);
    }
    _prefs.setDouble('volume', value);
    notifyListeners();
  }

  void volumeBy(double delta) {
    final current = volume;
    final v = (current + delta).clamp(0.0, 200.0).toDouble();
    setVolume(v);
    showOsd(volumeIcon(v), '${v.round()} %', progress: (v / 200).clamp(0.0, 1.0));
  }

  void toggleMute() {
    final currentVolume = volume;
    if (currentVolume > 0) {
      _lastVolume = currentVolume;
      setVolume(0);
      showOsd(Icons.volume_off_rounded, 'Silenciado', progress: 0);
    } else {
      final v = _lastVolume == 0 ? 100.0 : _lastVolume;
      setVolume(v);
      showOsd(volumeIcon(v), '${v.round()} %', progress: v / 100);
    }
  }

  void setRate(double r) {
    if (isVlcEngine) { vlcController.setPlaybackSpeed(r); } else { player.setRate(r); }
    showOsd(Icons.speed_rounded, 'Velocidad ${speedLabel(r)}');
  }

  void rateStep(int dir) {
    final cur = currentRate;
    var i = 0;
    for (var k = 0; k < kSpeeds.length; k++) {
      if ((kSpeeds[k] - cur).abs() < (kSpeeds[i] - cur).abs()) i = k;
    }
    i = (i + dir).clamp(0, kSpeeds.length - 1).toInt();
    setRate(kSpeeds[i]);
  }

  // ───────────────────────── Modos ─────────────────────────

  Future<void> cycleRepeat() => _enqueuePlayerOperation(() async {
    final nextRepeat = XlcRepeat.values[(repeat.index + 1) % XlcRepeat.values.length];
    if (isVlcEngine && playlist.isNotEmpty && currentPath != null) {
      final position = vlcController.value.position;
      final wasPlaying = playing;
      await vlcController.setPlaylist(
        playlist.asMap().entries.map((entry) => VlcMediaSource(
          uri: mediaUriForPath(entry.value),
          startPosition: entry.key == index ? position : Duration.zero,
        )).toList(),
        initialIndex: index,
        autoPlay: wasPlaying,
        autoAdvance: true,
        loopMode: switch (nextRepeat) {
          XlcRepeat.none => VlcPlaylistLoopMode.none,
          XlcRepeat.all => VlcPlaylistLoopMode.loopAll,
          XlcRepeat.one => VlcPlaylistLoopMode.loopOne,
        },
      );
    } else if (!isVlcEngine) {
      await player.setPlaylistMode(switch (nextRepeat) {
        XlcRepeat.none => PlaylistMode.none,
        XlcRepeat.all => PlaylistMode.loop,
        XlcRepeat.one => PlaylistMode.single,
      });
    }
    repeat = nextRepeat;
    showOsd(
      repeat == XlcRepeat.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
      switch (repeat) {
        XlcRepeat.none => 'Repetir: desactivado',
        XlcRepeat.all => 'Repetir: toda la lista',
        XlcRepeat.one => 'Repetir: este elemento',
      },
    );
    notifyListeners();
  });

  Future<void> toggleShuffle() => _enqueuePlayerOperation(() async {
    final nextShuffle = !shuffle;
    if (isVlcEngine && playlist.isNotEmpty && currentPath != null) {
      final position = vlcController.value.position;
      final wasPlaying = playing;
      if (nextShuffle) {
        _preShufflePlaylist = List<String>.of(playlist);
        await vlcController.shufflePlaylist();
      } else {
        final original = _preShufflePlaylist;
        if (original != null && original.isNotEmpty) {
          final found = original.indexOf(currentPath!);
          final selectedIndex = found < 0 ? 0 : found;
          await vlcController.setPlaylist(
            original.asMap().entries.map((entry) => VlcMediaSource(
              uri: mediaUriForPath(entry.value),
              startPosition: entry.key == selectedIndex ? position : Duration.zero,
            )).toList(),
            initialIndex: selectedIndex,
            autoPlay: wasPlaying,
            autoAdvance: true,
            loopMode: switch (repeat) {
              XlcRepeat.none => VlcPlaylistLoopMode.none,
              XlcRepeat.all => VlcPlaylistLoopMode.loopAll,
              XlcRepeat.one => VlcPlaylistLoopMode.loopOne,
            },
          );
        }
        _preShufflePlaylist = null;
      }
    } else if (isVlcEngine) {
      if (nextShuffle) _preShufflePlaylist = List<String>.of(playlist);
      else _preShufflePlaylist = null;
    } else {
      await player.setShuffle(nextShuffle);
    }
    shuffle = nextShuffle;
    showOsd(Icons.shuffle_rounded, shuffle ? 'Aleatorio: activado' : 'Aleatorio: desactivado');
    notifyListeners();
  });

  Future<void> setFullscreen(bool v) async {
    if (fullscreen == v || fullscreenTransition) return;
    fullscreenTransition = true;
    notifyListeners();
    try {
      await windowManager.setFullScreen(v);
      await WidgetsBinding.instance.endOfFrame;
      fullscreen = v;
    } catch (error) {
      toast('No se pudo cambiar la pantalla completa: $error');
    } finally {
      fullscreenTransition = false;
      notifyListeners();
    }
  }

  Future<void> toggleFullscreen() => setFullscreen(!fullscreen);

  void setPerformanceProfile(PlaybackProfile value) {
    if (performanceProfile == value) return;
    performanceProfile = value;
    _prefs.setInt('performanceProfile', value.index);
    toast('Perfil ' + value.label.toLowerCase() + ' guardado. La caché se aplicará al reiniciar.');
    notifyListeners();
  }

  void setMusicDynamicBackground(bool v) {
    musicDynamicBackground = v;
    _prefs.setBool('musicDynamicBackground', v);
    notifyListeners();
  }

  void setMusicShowMetadata(bool v) {
    musicShowMetadata = v;
    _prefs.setBool('musicShowMetadata', v);
    notifyListeners();
  }

  void setMusicAnimations(bool v) {
    musicAnimations = v;
    _prefs.setBool('musicAnimations', v);
    notifyListeners();
  }

  void setLibraryEnabled(bool v) {
    libraryEnabled = v;
    _prefs.setBool('libraryEnabled', v);
    notifyListeners();
  }

  void setRecursiveFolderScan(bool v) {
    recursiveFolderScan = v;
    _prefs.setBool('recursiveFolderScan', v);
    notifyListeners();
  }

  void setScanWholeComputer(bool v) {
    scanWholeComputer = v;
    _prefs.setBool('scanWholeComputer', v);
    notifyListeners();
  }

  void setRememberPlaylist(bool v) {
    rememberPlaylist = v;
    _prefs.setBool('rememberPlaylist', v);
    if (!v) {
      resumePlayback = false;
      _prefs.setBool('resumePlayback', false);
      _prefs.remove('lastPlaybackPath');
      _prefs.remove('lastPositionMs');
      _prefs.remove('savedPlaylist');
      _prefs.remove('savedPlaylistIndex');
    } else if (playlist.isNotEmpty) {
      _prefs.setStringList('savedPlaylist', playlist);
      _prefs.setInt('savedPlaylistIndex', index);
    }
    notifyListeners();
  }

  void setResumePlayback(bool v) {
    resumePlayback = v;
    _prefs.setBool('resumePlayback', v);
    if (!v) {
      _prefs.remove('lastPlaybackPath');
      _prefs.remove('lastPositionMs');
    }
    notifyListeners();
  }

  Future<void> restoreSession() async {
    if (!rememberPlaylist) return;
    final requestAtStart = _openRequestId;
    final saved = _prefs.getStringList('savedPlaylist') ?? const <String>[];
    if (saved.isEmpty) return;
    final oldIndex = (_prefs.getInt('savedPlaylistIndex') ?? 0)
        .clamp(0, saved.length - 1).toInt();
    final previouslySelected = saved[oldIndex];
    final checks = await Future.wait(saved.map((path) async {
      try {
        return isNetworkUrl(path) || (_isMedia(path) && await File(path).exists());
      } on FileSystemException {
        return false;
      }
    }));
    if (requestAtStart != _openRequestId || !rememberPlaylist) return;
    final valid = <String>[
      for (var i = 0; i < saved.length; i++)
        if (checks[i]) saved[i],
    ];
    if (valid.isEmpty) {
      toast('La lista guardada no contiene archivos disponibles');
      return;
    }
    final selectedIndex = valid.indexOf(previouslySelected);
    final savedIndex = selectedIndex < 0 ? 0 : selectedIndex;
    final lastPath = _prefs.getString('lastPlaybackPath');
    final lastPosition = (_prefs.getInt('lastPositionMs') ?? 0).clamp(0, 1 << 62);
    final resumePosition = resumePlayback && lastPath == valid[savedIndex] && lastPosition > 0
        ? Duration(milliseconds: lastPosition)
        : Duration.zero;

    await _enqueuePlayerOperation(() async {
      if (requestAtStart != _openRequestId || !rememberPlaylist) return;
      try {
        playlist = List<String>.of(valid);
        index = savedIndex;
        currentPath = valid[savedIndex];
        _stopped = false;
        isOpening = true;
        _lastPositionSaveBucket = -1;
        notifyListeners();
        if (isVlcEngine) {
          await vlcController.setPlaylist(
            valid.asMap().entries.map((entry) => VlcMediaSource(
              uri: mediaUriForPath(entry.value),
              startPosition: entry.key == savedIndex ? resumePosition : Duration.zero,
            )).toList(),
            initialIndex: savedIndex,
            autoPlay: false,
            autoAdvance: true,
            loopMode: switch (repeat) {
              XlcRepeat.none => VlcPlaylistLoopMode.none,
              XlcRepeat.all => VlcPlaylistLoopMode.loopAll,
              XlcRepeat.one => VlcPlaylistLoopMode.loopOne,
            },
          );
        } else {
          await player.open(
            Playlist(valid.map((path) => Media(path)).toList(), index: savedIndex),
            play: false,
          );
          if (resumePosition > Duration.zero) await player.seek(resumePosition);
        }
        await _applyPlaybackDelays();
        await _prefs.setStringList('savedPlaylist', valid);
        await _prefs.setInt('savedPlaylistIndex', savedIndex);
        toast('Lista de reproducción restaurada');
      } catch (error) {
        toast('No se pudo restaurar la sesión: $error');
      } finally {
        isOpening = false;
        notifyListeners();
      }
    });
  }

  void _savePlaybackPosition(Duration position, {bool force = false}) {
    if (!resumePlayback || currentPath == null || position.isNegative) return;
    final bucket = position.inSeconds ~/ 15;
    if (!force && bucket == _lastPositionSaveBucket) return;
    _lastPositionSaveBucket = bucket;
    _prefs.setString('lastPlaybackPath', currentPath!);
    _prefs.setInt('lastPositionMs', position.inMilliseconds);
  }

  /// Guarda la posición actual inmediatamente (por ejemplo, al cerrar la app).
  Future<void> savePlaybackPositionNow() async {
    if (!resumePlayback || currentPath == null) return;
    final pos = isVlcEngine
        ? (_vlcController?.value.position ?? Duration.zero)
        : (_player?.state.position ?? Duration.zero);
    if (pos.isNegative) return;
    await _prefs.setString('lastPlaybackPath', currentPath!);
    await _prefs.setInt('lastPositionMs', pos.inMilliseconds);
  }

  /// Sincroniza el estado interno si Windows cambia el modo pantalla completa.
  void syncFullscreenState(bool value) {
    if (fullscreen == value || fullscreenTransition) return;
    fullscreen = value;
    notifyListeners();
  }

  /// Guarda la geometría nativa de la ventana para restaurarla al abrir.
  Future<void> saveWindowGeometry({
    required double width,
    required double height,
    required double x,
    required double y,
    required bool maximized,
  }) async {
    await _prefs.setBool('windowMaximized', maximized);
    if (!maximized && width >= 900 && height >= 560) {
      await _prefs.setDouble('windowWidth', width);
      await _prefs.setDouble('windowHeight', height);
      await _prefs.setDouble('windowX', x);
      await _prefs.setDouble('windowY', y);
    }
  }

  void setShowPlaylist(bool v) {
    showPlaylist = v;
    _prefs.setBool('showPlaylist', v);
    notifyListeners();
  }

  void setSeparateSeek(bool v) {
    separateSeek = v;
    _prefs.setBool('separateSeek', v);
    notifyListeners();
  }

  void setProgressStyle(ProgressStyle v) {
    progressStyle = v;
    _prefs.setInt('progressStyle', v.index);
    notifyListeners();
  }

  void setCompactBars(bool v) {
    compactBars = v;
    _prefs.setBool('compactBars', v);
    notifyListeners();
  }

  void setFloatingBar(bool v) {
    floatingBar = v;
    _prefs.setBool('floatingBar', v);
    notifyListeners();
  }

  void toggleMinimal() {
    minimal = !minimal;
    notifyListeners();
  }

  Future<void> toggleAlwaysOnTop() async {
    alwaysOnTop = !alwaysOnTop;
    await _prefs.setBool('alwaysOnTop', alwaysOnTop);
    await windowManager.setAlwaysOnTop(alwaysOnTop);
    notifyListeners();
  }

  void setAudioPitch(double value) {
    audioPitch = value.clamp(0.5, 2.0).toDouble();
    _prefs.setDouble('audioPitch', audioPitch);
    if (!isVlcEngine) player.setPitch(audioPitch);
    notifyListeners();
  }

  void setSubtitleFontSize(double value) {
    subtitleFontSize = value.clamp(14.0, 40.0).toDouble();
    _prefs.setDouble('subtitleFontSize', subtitleFontSize);
    _applyVlcSubtitleStyle();
    notifyListeners();
  }

  void setSubtitleTextColor(int value) {
    subtitleTextColor = value;
    _prefs.setInt('subtitleTextColor', value);
    _applyVlcSubtitleStyle();
    notifyListeners();
  }

  void setSubtitleBackgroundColor(int value) {
    subtitleBackgroundColor = value;
    _prefs.setInt('subtitleBackgroundColor', value);
    _applyVlcSubtitleStyle();
    notifyListeners();
  }

  void setFit(BoxFit f) {
    fit = f;
    _prefs.setString('fit', switch (f) {
      BoxFit.contain => 'contain',
      BoxFit.fill => 'fill',
      _ => 'cover',
    });
    showOsd(Icons.aspect_ratio_rounded, switch (f) {
      BoxFit.cover => 'Video: rellenar',
      BoxFit.fill => 'Video: estirar',
      _ => 'Video: ajustar',
    });
    notifyListeners();
  }

  // ───────────────────────── Pistas ─────────────────────────

  List<TrackEntry> audioEntries() => isVlcEngine
      ? [for (final t in _vlcAudioTracks) TrackEntry(_trackLabel(t.id.toString(), t.name, t.language), _vlcAudioSelected == t.id, () { _vlcAudioSelected = t.id; vlcController.setAudioTrack(t.id); notifyListeners(); })]
      : [for (final t in player.state.tracks.audio) TrackEntry(_trackLabel(t.id, t.title, t.language), player.state.track.audio.id == t.id, () => player.setAudioTrack(t))];

  List<TrackEntry> subtitleEntries() => isVlcEngine
      ? [for (final t in _vlcSubtitleTracks) TrackEntry(_trackLabel(t.id.toString(), t.name, t.language), _vlcSubtitleSelected == t.id, () { _vlcSubtitleSelected = t.id; vlcController.setSubtitleTrack(t.id); notifyListeners(); })]
      : [for (final t in player.state.tracks.subtitle) TrackEntry(_trackLabel(t.id, t.title, t.language), player.state.track.subtitle.id == t.id, () => player.setSubtitleTrack(t))];

  Future<void> pickSubtitle() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['srt', 'ass', 'ssa', 'vtt', 'sub'],
    );
    final path = file?.path;
    if (path != null) {
      if (isVlcEngine) {
        await vlcController.addSubtitle(Uri.file(path));
        await _refreshVlcTracks();
      } else {
        await player.setSubtitleTrack(SubtitleTrack.uri(path));
      }
      showOsd(Icons.subtitles_rounded, 'Subtítulos cargados');
    }
  }

  // ───────────────────────── Tema ─────────────────────────

  void setLanguageCode(String code) {
    if (languageCode == code) return;
    languageCode = code;
    _prefs.setString('languageCode', code);
    notifyListeners();
  }

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    _prefs.setInt('themeMode', m.index);
    notifyListeners();
  }

  void setPalette(int i) {
    paletteIndex = i;
    _prefs.setInt('palette', i);
    notifyListeners();
  }

  void finishCredits() {
    showCredits = false;
    // Los créditos son la primera pantalla del flujo de bienvenida. Aunque
    // una instalación anterior ya estuviera marcada como configurada, al
    // continuar desde aquí debe abrirse el asistente y no saltar al player.
    showWelcome = true;
    _prefs.setBool('creditsSeen', true);
    notifyListeners();
  }

  void openWelcome() {
    showWelcome = true;
    notifyListeners();
  }

  void finishWelcome() {
    onboarded = true;
    showWelcome = false;
    _prefs.setBool('onboarded', true);
    notifyListeners();
  }

  /// Windows no permite fijarse como predeterminada a sí misma: se abre la
  /// pantalla de "Aplicaciones predeterminadas" para que el usuario elija.
  Future<void> openDefaultApps() async {
    try {
      await Process.run('explorer.exe', ['ms-settings:defaultapps']);
    } catch (_) {
      toast('No se pudo abrir la configuración de Windows');
    }
  }

  void setAutoUpdate(bool v) {
    autoUpdate = v;
    _prefs.setBool('autoUpdate', v);
    notifyListeners();
  }

  Future<void> checkUpdatesOnStart() async {
    await updater.init();
    if (!autoUpdate) return;
    await Future<void>.delayed(const Duration(seconds: 4));
    await updater.check();
    if (updater.status == UpdateStatus.available) {
      messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 12),
          content: Text('Nueva versión ${updater.latestVersion} disponible'),
          action: SnackBarAction(
            label: 'Ver',
            onPressed: () {
              final ctx = navigatorKey.currentContext;
              if (ctx != null) showUpdateDialog(ctx, this, check: false);
            },
          ),
        ));
    }
  }

  void setSystemAccent(bool v) {
    useSystemAccent = v;
    _prefs.setBool('systemAccent', v);
    notifyListeners();
  }

  // ───────────────────────── Funciones avanzadas ─────────────────────────

  Future<void> openUrl(String rawUrl, {bool append = false}) async {
    final trimmed = rawUrl.trim();
    if (!isNetworkUrl(trimmed)) {
      toast('URL no válida (usa http://, https:// o rtsp://)');
      return;
    }
    await openFiles([trimmed], append: append);
  }

  Future<void> togglePipMode() async {
    if (pipMode) {
      pipMode = false;
      minimal = _prePipMinimal;
      alwaysOnTop = _prePipAlwaysOnTop;
      await windowManager.setAlwaysOnTop(alwaysOnTop);
      await windowManager.setMinimumSize(const Size(900, 560));
      if (_prePipBounds != null) {
        await windowManager.setBounds(_prePipBounds!);
      }
      showOsd(Icons.picture_in_picture_alt_rounded, 'Modo normal');
    } else {
      if (fullscreen) await setFullscreen(false);
      _prePipBounds = await windowManager.getBounds();
      _prePipAlwaysOnTop = alwaysOnTop;
      _prePipMinimal = minimal;
      pipMode = true;
      minimal = true;
      alwaysOnTop = true;
      await windowManager.setMinimumSize(const Size(320, 190));
      await windowManager.setSize(const Size(440, 260));
      await windowManager.setAlwaysOnTop(true);
      showOsd(Icons.picture_in_picture_alt_rounded, 'Mini-reproductor (PiP)');
    }
    notifyListeners();
  }

  Duration get currentPosition =>
      isVlcEngine ? (vlcController.value.position) : player.state.position;

  Duration get currentDuration =>
      isVlcEngine ? (vlcController.value.duration) : player.state.duration;

  void setLoopA() {
    if (currentPath == null) return;
    loopA = currentPosition;
    if (loopB != null && loopB! <= loopA!) loopB = null;
    showOsd(Icons.repeat_rounded, 'Punto A fijado');
    notifyListeners();
  }

  void setLoopB() {
    if (currentPath == null || loopA == null) {
      toast('Fija primero el punto A');
      return;
    }
    final pos = currentPosition;
    if (pos <= loopA!) {
      toast('El punto B debe ser posterior al punto A');
      return;
    }
    loopB = pos;
    showOsd(Icons.repeat_on_rounded, 'Bucle A-B activado');
    notifyListeners();
  }

  void clearLoopAB() {
    loopA = null;
    loopB = null;
    showOsd(Icons.repeat_rounded, 'Bucle A-B desactivado');
    notifyListeners();
  }

  void _checkAbLoop(Duration pos) {
    final a = loopA;
    final b = loopB;
    if (a != null && b != null && pos >= b) {
      if (isVlcEngine) {
        vlcController.seekTo(a);
      } else {
        player.seek(a);
      }
    }
  }

  void rotateVideo() {
    videoRotation = (videoRotation + 90) % 360;
    showOsd(Icons.rotate_right_rounded, 'Rotación $videoRotation°');
    notifyListeners();
  }

  void toggleFlipVideo() {
    videoFlipH = !videoFlipH;
    showOsd(Icons.flip_rounded, videoFlipH ? 'Espejo activado' : 'Espejo desactivado');
    notifyListeners();
  }

  void resetVideoTransform() {
    videoRotation = 0;
    videoFlipH = false;
    notifyListeners();
  }

  Future<void> _applyPlaybackDelays() async {
    final audioSeconds = (audioDelayMs / 1000.0).toStringAsFixed(3);
    final subtitleSeconds = (subtitleDelayMs / 1000.0).toStringAsFixed(3);
    if (isVlcEngine) {
      try {
        await (vlcController as dynamic).setAudioDelay(audioDelayMs.round());
      } catch (_) {}
      try {
        await (vlcController as dynamic).setSpuDelay(subtitleDelayMs.round());
      } catch (_) {}
    } else {
      try {
        await (player.platform as dynamic).setProperty('audio-delay', audioSeconds);
      } catch (_) {}
      try {
        await (player.platform as dynamic).setProperty('sub-delay', subtitleSeconds);
      } catch (_) {}
    }
  }

  Future<void> setAudioDelay(double ms) async {
    audioDelayMs = ms.clamp(-5000.0, 5000.0).toDouble();
    await _prefs.setDouble('audioDelayMs', audioDelayMs);
    await _applyPlaybackDelays();
    showOsd(Icons.audiotrack_rounded, 'Audio: ${audioDelayMs.round()} ms');
    notifyListeners();
  }

  Future<void> setSubtitleDelay(double ms) async {
    subtitleDelayMs = ms.clamp(-5000.0, 5000.0).toDouble();
    await _prefs.setDouble('subtitleDelayMs', subtitleDelayMs);
    await _applyPlaybackDelays();
    showOsd(Icons.subtitles_rounded, 'Subtítulos: ${subtitleDelayMs.round()} ms');
    notifyListeners();
  }

  void setEqBand(int band, double db) {
    if (band < 0 || band >= 10) return;
    eqBands[band] = db.clamp(-12.0, 12.0).toDouble();
    eqPreset = 'Personalizado';
    _applyEqualizer();
    notifyListeners();
  }

  void applyEqPreset(String name) {
    final preset = kEqPresets[name];
    if (preset == null) return;
    eqPreset = name;
    eqBands = List<double>.of(preset);
    _applyEqualizer();
    showOsd(Icons.equalizer_rounded, 'EQ: $name');
    notifyListeners();
  }

  void _applyEqualizer() {
    _prefs.setString('eqPreset', eqPreset);
    _prefs.setStringList('eqBands', eqBands.map((e) => e.toStringAsFixed(1)).toList());
    final isFlat = eqBands.every((v) => v.abs() < 0.05);
    if (!isVlcEngine) {
      try {
        if (isFlat) {
          (player.platform as dynamic).setProperty('af', '');
        } else {
          final gains = eqBands.asMap().entries
              .map((e) => '${e.key + 1}b=${(e.value + 12.0).clamp(0.0, 24.0).toStringAsFixed(1)}')
              .join(':');
          (player.platform as dynamic).setProperty('af', 'superequalizer=$gains');
        }
      } catch (_) {}
    }
  }

  Future<void> takeScreenshot() async {
    if (currentPath == null) return;
    try {
      final home = Platform.environment['USERPROFILE'] ?? Directory.current.path;
      final outDir = Directory('$home${Platform.pathSeparator}Pictures${Platform.pathSeparator}XLC M3 Player');
      if (!await outDir.exists()) await outDir.create(recursive: true);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final outPath = '${outDir.path}${Platform.pathSeparator}xlc_$stamp.png';
      if (!isVlcEngine) {
        final bytes = await player.screenshot();
        if (bytes != null && bytes.isNotEmpty) {
          await File(outPath).writeAsBytes(bytes);
          showOsd(Icons.camera_alt_rounded, 'Captura guardada');
          toast('Captura guardada en $outPath');
          return;
        }
      } else {
        await (vlcController as dynamic).takeSnapshot(File(outPath));
        showOsd(Icons.camera_alt_rounded, 'Captura guardada');
        toast('Captura guardada en $outPath');
        return;
      }
      toast('No se pudo capturar el fotograma actual');
    } catch (e) {
      toast('Error al capturar fotograma: $e');
    }
  }

  void setSleepTimer(Duration? duration, {bool afterCurrent = false}) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepRemaining = duration;
    sleepAfterCurrent = afterCurrent;
    if (afterCurrent) {
      showOsd(Icons.bedtime_rounded, 'Pausar al terminar el vídeo');
      notifyListeners();
      return;
    }
    if (duration == null) {
      showOsd(Icons.bedtime_off_rounded, 'Temporizador desactivado');
      notifyListeners();
      return;
    }
    showOsd(Icons.bedtime_rounded, 'Temporizador: ${duration.inMinutes} min');
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      final rem = sleepRemaining;
      if (rem == null || rem <= const Duration(seconds: 1)) {
        t.cancel();
        _sleepTimer = null;
        sleepRemaining = null;
        if (playing) togglePlay();
        showOsd(Icons.bedtime_rounded, 'Temporizador completado');
        notifyListeners();
      } else {
        sleepRemaining = rem - const Duration(seconds: 1);
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void cancelSleepTimer() => setSleepTimer(null);

  Future<void> exportM3u() async {
    if (playlist.isEmpty) {
      toast('La lista está vacía');
      return;
    }
    final bytes = Uint8List.fromList(utf8.encode(buildM3uContent(playlist)));
    final saveUri = await FilePicker.saveFile(
      dialogTitle: 'Guardar lista de reproducción',
      fileName: 'lista_xlc.m3u8',
      type: FileType.custom,
      allowedExtensions: const ['m3u8', 'm3u'],
      bytes: bytes,
    );
    if (saveUri == null) return;
    toast('Lista guardada');
  }

  Future<void> importM3u() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['m3u', 'm3u8'],
    );
    if (picked.isEmpty) return;
    final path = picked.first.path;
    if (path == null) return;
    final content = await File(path).readAsString();
    final items = parseM3uContent(content, baseDir: File(path).parent.path);
    if (items.isEmpty) {
      toast('La lista no contiene rutas válidas');
      return;
    }
    await openFiles(items);
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    setKeepAwake(active: false);
    _musicMetadataRequest++;
    for (final s in _subs) {
      s.cancel();
    }
    _osdTimer?.cancel();
    _bumpTimer?.cancel();
    osd.dispose();
    bump.dispose();
    updater.dispose();
    _disposeVlc();
    _disposeMpv();
    super.dispose();
  }
}
