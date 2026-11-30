import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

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

String fileNameOf(String path) => path.split(RegExp(r'[\\/]')).last;

class AppState extends ChangeNotifier {
  AppState(this._prefs) {
    themeMode = ThemeMode.values[(_prefs.getInt('themeMode') ?? 0).clamp(0, 2)];
    paletteIndex = (_prefs.getInt('palette') ?? 0).clamp(0, kPalette.length - 1);
    useSystemAccent = _prefs.getBool('systemAccent') ?? true;
    recents = List.of(_prefs.getStringList('recents') ?? const []);
    player = Player();
    controller = VideoController(player);
    player.setVolume(_prefs.getDouble('volume') ?? 100);
  }

  final SharedPreferences _prefs;
  late final Player player;
  late final VideoController controller;

  late ThemeMode themeMode;
  late int paletteIndex;
  late bool useSystemAccent;
  late List<String> recents;

  String? currentPath;
  int pageIndex = 0;
  bool fullscreen = false;
  bool loop = false;

  Color get seed => kPalette[paletteIndex].$2;

  void setPage(int i) {
    pageIndex = i;
    notifyListeners();
  }

  Future<void> pickAndOpen() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.video);
    final path = r?.files.single.path;
    if (path != null) await openFile(path);
  }

  Future<void> openFile(String path) async {
    currentPath = path;
    pageIndex = 0;
    recents
      ..remove(path)
      ..insert(0, path);
    if (recents.length > 15) recents.removeRange(15, recents.length);
    await _prefs.setStringList('recents', recents);
    notifyListeners();
    await player.open(Media(path));
  }

  Future<void> removeRecent(String path) async {
    recents.remove(path);
    await _prefs.setStringList('recents', recents);
    notifyListeners();
  }

  Future<void> clearRecents() async {
    recents.clear();
    await _prefs.setStringList('recents', recents);
    notifyListeners();
  }

  void setVolume(double v) {
    final value = v.clamp(0.0, 100.0).toDouble();
    player.setVolume(value);
    _prefs.setDouble('volume', value);
  }

  Future<void> toggleLoop() async {
    loop = !loop;
    await player.setPlaylistMode(loop ? PlaylistMode.single : PlaylistMode.none);
    notifyListeners();
  }

  Future<void> setFullscreen(bool v) async {
    fullscreen = v;
    await windowManager.setFullScreen(v);
    notifyListeners();
  }

  Future<void> toggleFullscreen() => setFullscreen(!fullscreen);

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

  void setSystemAccent(bool v) {
    useSystemAccent = v;
    _prefs.setBool('systemAccent', v);
    notifyListeners();
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }
}
