import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:expressive_m3/expressive_m3.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';

enum LibraryMediaFilter { all, videos, music }

const _kSystemDirNames = <String>{
  'windows',
  'program files',
  'program files (x86)',
  'programdata',
  'appdata',
  r'$recycle.bin',
  'system volume information',
  'recovery',
  'msocache',
  'perflogs',
  'node_modules',
  '.git',
  '.dart_tool',
  'build',
  '.cache',
};

/// Indica si una carpeta debe omitirse al explorar todo el ordenador.
bool isExcludedSystemFolder(String path) {
  final clean = path.replaceAll('\\', '/').replaceAll(RegExp(r'/$'), '');
  final name = clean.split('/').last.toLowerCase();
  if (name.isEmpty) return false;
  if (_kSystemDirNames.contains(name)) return true;
  if (name.startsWith('.') || name.startsWith(r'$')) return true;
  return false;
}

/// Filtra rutas multimedia según la pestaña activa (Todo / Vídeos / Música).
List<String> filterMediaByKind(List<String> files, LibraryMediaFilter filter) {
  return switch (filter) {
    LibraryMediaFilter.all => files,
    LibraryMediaFilter.videos => files.where((f) => !isAudioFilePath(f)).toList(),
    LibraryMediaFilter.music => files.where(isAudioFilePath).toList(),
  };
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.app});
  final AppState app;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryGroup {
  const _LibraryGroup({
    required this.path,
    required this.title,
    required this.files,
    this.cover,
  });
  final String path;
  final String title;
  final List<String> files;
  final String? cover;

  Map<String, dynamic> toJson() => {
        'path': path,
        'title': title,
        'files': files,
        if (cover != null) 'cover': cover,
      };

  static _LibraryGroup? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final path = raw['path'];
    final title = raw['title'];
    final files = raw['files'];
    if (path is! String || title is! String || files is! List) return null;
    return _LibraryGroup(
      path: path,
      title: title,
      files: files.whereType<String>().toList(),
      cover: raw['cover'] is String ? raw['cover'] as String : null,
    );
  }
}

class _LibraryPageState extends State<LibraryPage> {
  final TextEditingController _search = TextEditingController();
  final List<String> _roots = [];
  final Map<String, String> _covers = {};
  List<_LibraryGroup> _groups = [];
  LibraryMediaFilter _filter = LibraryMediaFilter.all;
  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  int _scanGeneration = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _roots
      ..clear()
      ..addAll(prefs.getStringList('libraryFolders') ?? const <String>[]);
    final raw = prefs.getString('libraryCovers');
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _covers
            ..clear()
            ..addEntries(decoded.entries.where((e) => e.value is String).map(
              (e) => MapEntry(e.key, e.value as String),
            ));
        }
      } on FormatException {
        // Preferencias dañadas: la biblioteca puede reconstruirse sin ellas.
      }
    }
    var hasCache = false;
    final cachedRaw = prefs.getString('libraryCache');
    if (cachedRaw != null) {
      try {
        final decoded = jsonDecode(cachedRaw);
        if (decoded is List) {
          final cached = decoded
              .map(_LibraryGroup.fromJson)
              .whereType<_LibraryGroup>()
              .toList();
          if (cached.isNotEmpty && mounted) {
            hasCache = true;
            setState(() {
              _groups = cached;
              _loading = false;
            });
          }
        }
      } on FormatException {
        // Ignora caché dañada.
      }
    }
    await _scan(silent: hasCache);
  }

  Future<void> _saveRoots() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('libraryFolders', _roots);
  }

  Future<void> _saveCovers() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('libraryCovers', jsonEncode(_covers));
  }

  Future<void> _saveCache(List<_LibraryGroup> groups) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'libraryCache',
      jsonEncode(groups.map((g) => g.toJson()).toList()),
    );
  }

  String _basename(String path) {
    final clean = path.replaceAll('\\', '/').replaceAll(RegExp(r'/$'), '');
    return clean.split('/').last;
  }

  Future<void> _scan({bool silent = false}) async {
    if (!mounted) return;
    final generation = ++_scanGeneration;
    setState(() {
      if (!silent) _loading = true;
      _refreshing = true;
      _error = null;
    });
    try {
      final roots = List<String>.of(_roots);
      final covers = Map<String, String>.of(_covers);
      final recursive = widget.app.recursiveFolderScan;
      final scanWhole = widget.app.scanWholeComputer;

      final payload = await Isolate.run(() {
        bool isMediaFile(String path) {
          final dot = path.lastIndexOf('.');
          return dot >= 0 &&
              kMediaExtensions.contains(path.substring(dot + 1).toLowerCase());
        }

        String baseNameOf(String path) {
          final clean = path.replaceAll('\\', '/').replaceAll(RegExp(r'/$'), '');
          final last = clean.split('/').last;
          return last.isEmpty ? path : last;
        }

        String? findAutoCover(String folder) {
          const names = [
            'poster.jpg', 'poster.jpeg', 'poster.png', 'poster.webp',
            'cover.jpg', 'cover.jpeg', 'cover.png', 'cover.webp',
            'folder.jpg', 'folder.jpeg', 'folder.png', 'folder.webp',
          ];
          for (final name in names) {
            final file = File('$folder${Platform.pathSeparator}$name');
            if (file.existsSync()) return file.path;
          }
          return null;
        }

        final scanRoots = <String>[...roots];
        if (scanWhole) {
          if (Platform.isWindows) {
            for (var code = 67; code <= 90; code++) {
              final drive = '${String.fromCharCode(code)}:\\';
              if (Directory(drive).existsSync() && !scanRoots.contains(drive)) {
                scanRoots.add(drive);
              }
            }
          } else {
            final home = Platform.environment['HOME'];
            if (home != null && home.isNotEmpty && !scanRoots.contains(home)) {
              scanRoots.add(home);
            }
          }
        }

        final grouped = <String, List<String>>{};
        final errors = <String>[];

        for (final root in scanRoots) {
          final rootDir = Directory(root);
          if (!rootDir.existsSync()) {
            errors.add('No existe: $root');
            continue;
          }
          final isDriveRoot =
              Platform.isWindows && RegExp(r'^[A-Za-z]:\\?$').hasMatch(root);
          final stack = <Directory>[rootDir];
          while (stack.isNotEmpty) {
            final dir = stack.removeLast();
            List<FileSystemEntity> entries;
            try {
              entries = dir.listSync(followLinks: false);
            } on FileSystemException {
              continue;
            }
            for (final entity in entries) {
              if (entity is Directory) {
                if ((recursive || isDriveRoot) &&
                    !isExcludedSystemFolder(entity.path)) {
                  stack.add(entity);
                }
                continue;
              }
              if (entity is! File || !isMediaFile(entity.path)) continue;
              if (isDriveRoot || scanWhole) {
                final parent = entity.parent.path;
                (grouped[parent] ??= <String>[]).add(entity.path);
              } else {
                final normalized = entity.path.replaceAll('\\', '/');
                final normalizedRoot =
                    root.replaceAll('\\', '/').replaceAll(RegExp(r'/$'), '');
                final relative = normalized.length > normalizedRoot.length
                    ? normalized
                        .substring(normalizedRoot.length)
                        .replaceFirst(RegExp(r'^/'), '')
                    : baseNameOf(entity.path);
                final parts = relative.split('/');
                final groupPath = parts.length > 1
                    ? '$root${Platform.pathSeparator}${parts.first}'
                    : root;
                (grouped[groupPath] ??= <String>[]).add(entity.path);
              }
            }
          }
        }

        final groups = <Map<String, dynamic>>[];
        for (final entry in grouped.entries) {
          entry.value.sort(
            (a, b) => baseNameOf(a).toLowerCase().compareTo(baseNameOf(b).toLowerCase()),
          );
          String? cover;
          try {
            final manual = covers[entry.key];
            final manualExists = manual != null && File(manual).existsSync();
            cover = manualExists ? manual : findAutoCover(entry.key);
          } on FileSystemException {
            cover = null;
          }
          groups.add({
            'path': entry.key,
            'title': baseNameOf(entry.key),
            'files': entry.value,
            if (cover != null) 'cover': cover,
          });
        }
        groups.sort((a, b) => (a['title'] as String)
            .toLowerCase()
            .compareTo((b['title'] as String).toLowerCase()));
        return (groups: groups, errors: errors);
      });

      if (!mounted || generation != _scanGeneration) return;
      final result = payload.groups
          .map(_LibraryGroup.fromJson)
          .whereType<_LibraryGroup>()
          .toList();
      await _saveCache(result);
      if (!mounted || generation != _scanGeneration) return;
      setState(() {
        _groups = result;
        _error = payload.errors.isEmpty
            ? null
            : payload.errors.take(3).join('\n');
      });
    } catch (error) {
      if (!mounted || generation != _scanGeneration) return;
      setState(() {
        _error = 'No se pudo completar la exploración: $error';
      });
    } finally {
      if (mounted && generation == _scanGeneration) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  Future<void> _addFolder() async {
    final selectedDirectory = await FilePicker.pickDirectory();
    final selected = selectedDirectory?.toFilePath();
    if (!mounted || selected == null || selected.isEmpty || _roots.contains(selected)) return;
    setState(() => _roots.add(selected));
    await _saveRoots();
    await _scan();
  }

  Future<void> _removeFolder(String root) async {
    setState(() {
      _roots.remove(root);
      _covers.removeWhere((key, _) =>
          key == root || key.startsWith('$root${Platform.pathSeparator}'));
    });
    await _saveRoots();
    await _saveCovers();
    await _scan();
  }

  Future<void> _changeCover(_LibraryGroup group) async {
    final selected = await FilePicker.pickFile(type: FileType.image);
    final path = selected?.path;
    if (!mounted || path == null || path.isEmpty) return;
    _covers[group.path] = path;
    await _saveCovers();
    await _scan();
  }

  List<_LibraryGroup> get _filtered {
    final query = _search.text.trim().toLowerCase();
    final result = <_LibraryGroup>[];
    for (final group in _groups) {
      final matchingFiles = filterMediaByKind(group.files, _filter);
      if (matchingFiles.isEmpty) continue;
      if (query.isNotEmpty &&
          !group.title.toLowerCase().contains(query) &&
          !matchingFiles.any((f) => _basename(f).toLowerCase().contains(query))) {
        continue;
      }
      result.add(_LibraryGroup(
        path: group.path,
        title: group.title,
        files: matchingFiles,
        cover: group.cover,
      ));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final groups = _filtered;
    final scanWhole = widget.app.scanWholeComputer;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Biblioteca multimedia'),
        actions: [
          if (_refreshing && !_loading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          IconButton(tooltip: 'Añadir carpeta', onPressed: _addFolder, icon: const Icon(Icons.create_new_folder_outlined)),
          IconButton(tooltip: 'Volver a explorar', onPressed: () => _scan(), icon: const Icon(Icons.refresh_rounded)),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Buscar películas, series, vídeos o música…',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _search.text.isEmpty ? null : IconButton(
                        tooltip: 'Limpiar búsqueda',
                        onPressed: () { _search.clear(); setState(() {}); },
                        icon: const Icon(Icons.close_rounded),
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SegmentedButton<LibraryMediaFilter>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: LibraryMediaFilter.all,
                      icon: Icon(Icons.perm_media_rounded, size: 18),
                      label: Text('Todo'),
                    ),
                    ButtonSegment(
                      value: LibraryMediaFilter.videos,
                      icon: Icon(Icons.movie_rounded, size: 18),
                      label: Text('Vídeos'),
                    ),
                    ButtonSegment(
                      value: LibraryMediaFilter.music,
                      icon: Icon(Icons.music_note_rounded, size: 18),
                      label: Text('Música'),
                    ),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (s) => setState(() => _filter = s.first),
                ),
              ],
            ),
          ),
          if (_roots.isNotEmpty || scanWhole)
            SizedBox(
              height: 42,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                children: [
                  if (scanWhole)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Chip(
                        avatar: const Icon(Icons.computer_rounded, size: 18),
                        label: const Text('Todo el ordenador'),
                      ),
                    ),
                  for (var index = 0; index < _roots.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FadeSlideIn(
                        key: ValueKey(_roots[index]),
                        index: index,
                        from: const Offset(12, 0),
                        child: InputChip(
                          avatar: const Icon(Icons.folder_rounded, size: 18),
                          label: Text(_basename(_roots[index])),
                          onDeleted: () => _removeFolder(_roots[index]),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: widget.app.reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              child: _loading
                  ? Center(
                      key: const ValueKey('lib-loading'),
                      child: ExpressiveLoadingIndicator(
                        size: 42,
                        color: cs.primary,
                      ),
                    )
                  : groups.isEmpty
                      ? Center(
                          key: const ValueKey('lib-empty'),
                          child: FadeSlideIn(
                            from: const Offset(0, 18),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.video_library_outlined,
                                        size: 64, color: cs.onSurfaceVariant),
                                    const SizedBox(height: 16),
                                    Text(
                                      _roots.isEmpty && !scanWhole
                                          ? 'Añade una carpeta para crear tu biblioteca'
                                          : 'No se encontraron archivos multimedia',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context).textTheme.titleLarge,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _roots.isEmpty && !scanWhole
                                          ? 'XLC explorará las carpetas que elijas y agrupará los vídeos y música por carpeta.'
                                          : 'Comprueba el filtro seleccionado o añade otra ubicación.',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(color: cs.onSurfaceVariant),
                                    ),
                                    if (_error != null) ...[
                                      const SizedBox(height: 12),
                                      Text(_error!, style: TextStyle(color: cs.error)),
                                    ],
                                    const SizedBox(height: 20),
                                    FilledButton.icon(
                                        onPressed: _addFolder,
                                        icon: const Icon(Icons.add_rounded),
                                        label: const Text('Añadir carpeta')),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      : GridView.builder(
                          key: const ValueKey('lib-grid'),
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 220,
                            mainAxisSpacing: 18,
                            crossAxisSpacing: 18,
                            childAspectRatio: 0.68,
                          ),
                          itemCount: groups.length,
                          itemBuilder: (context, index) {
                            final group = groups[index];
                            final musicOnly = group.files.isNotEmpty &&
                                group.files.every(isAudioFilePath);
                            final countLabel = switch (_filter) {
                              LibraryMediaFilter.videos => group.files.length == 1
                                  ? '1 vídeo'
                                  : '${group.files.length} vídeos',
                              LibraryMediaFilter.music => group.files.length == 1
                                  ? '1 pista'
                                  : '${group.files.length} pistas',
                              LibraryMediaFilter.all => group.files.length == 1
                                  ? '1 elemento'
                                  : '${group.files.length} episodios / archivos',
                            };
                            return FadeSlideIn(
                              key: ValueKey(
                                  '${_filter.name}:${group.title}|${group.files.isEmpty ? '' : group.files.first}'),
                              index: index,
                              from: const Offset(0, 18),
                              child: Card(
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () {
                                    widget.app.openFiles(group.files);
                                    Navigator.of(context).pop();
                                  },
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            if (group.cover != null)
                                              Image.file(File(group.cover!),
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      _coverFallback(cs, music: musicOnly))
                                            else
                                              _coverFallback(cs, music: musicOnly),
                                            Positioned(
                                              top: 6,
                                              right: 6,
                                              child: Material(
                                                color: Colors.black54,
                                                borderRadius: BorderRadius.circular(24),
                                                child: PopupMenuButton<String>(
                                                  tooltip: 'Opciones de carátula',
                                                  icon: const Icon(
                                                      Icons.more_vert_rounded,
                                                      color: Colors.white),
                                                  onSelected: (value) {
                                                    if (value == 'cover') {
                                                      _changeCover(group);
                                                    }
                                                  },
                                                  itemBuilder: (_) => const [
                                                    PopupMenuItem(
                                                        value: 'cover',
                                                        child: Text('Cambiar carátula')),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(group.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleSmall),
                                            const SizedBox(height: 3),
                                            Text(
                                              countLabel,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(color: cs.onSurfaceVariant),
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
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _coverFallback(ColorScheme cs, {bool music = false}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: music
              ? [cs.secondaryContainer, cs.primaryContainer]
              : [cs.primaryContainer, cs.tertiaryContainer],
        ),
      ),
      child: Center(
        child: Icon(
          music ? Icons.library_music_rounded : Icons.video_library_rounded,
          size: 58,
          color: cs.onPrimaryContainer,
        ),
      ),
    );
  }
}
