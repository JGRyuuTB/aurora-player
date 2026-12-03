import 'dart:convert';
import 'dart:io';

import 'package:expressive_m3/expressive_m3.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';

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
}

class _LibraryPageState extends State<LibraryPage> {
  final TextEditingController _search = TextEditingController();
  final List<String> _roots = [];
  final Map<String, String> _covers = {};
  List<_LibraryGroup> _groups = [];
  bool _loading = true;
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
    await _scan();
  }

  Future<void> _saveRoots() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('libraryFolders', _roots);
  }

  Future<void> _saveCovers() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('libraryCovers', jsonEncode(_covers));
  }

  String _basename(String path) {
    final clean = path.replaceAll('\\', '/').replaceAll(RegExp(r'/$'), '');
    return clean.split('/').last;
  }

  bool _isMedia(String path) {
    final dot = path.lastIndexOf('.');
    return dot >= 0 && kMediaExtensions.contains(path.substring(dot + 1).toLowerCase());
  }

  Future<String?> _findAutomaticCover(String folder) async {
    const names = [
      'poster.jpg', 'poster.jpeg', 'poster.png', 'poster.webp',
      'cover.jpg', 'cover.jpeg', 'cover.png', 'cover.webp',
      'folder.jpg', 'folder.jpeg', 'folder.png', 'folder.webp',
    ];
    for (final name in names) {
      final file = File('$folder${Platform.pathSeparator}$name');
      if (await file.exists()) return file.path;
    }
    return null;
  }

  Future<void> _scan() async {
    if (!mounted) return;
    final generation = ++_scanGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    final grouped = <String, List<String>>{};
    final scanErrors = <String>[];
    try {
      for (final root in List<String>.of(_roots)) {
        if (!mounted || generation != _scanGeneration) return;
        try {
          final directory = Directory(root);
          if (!await directory.exists()) {
            scanErrors.add('No existe: $root');
            continue;
          }
          await for (final entity in directory.list(
            recursive: widget.app.recursiveFolderScan,
            followLinks: false,
          )) {
            if (!mounted || generation != _scanGeneration) return;
            if (entity is! File || !_isMedia(entity.path)) continue;
            final normalized = entity.path.replaceAll('\\', '/');
            final normalizedRoot = root.replaceAll('\\', '/').replaceAll(RegExp(r'/$'), '');
            final relative = normalized.length > normalizedRoot.length
                ? normalized.substring(normalizedRoot.length).replaceFirst(RegExp(r'^/'), '')
                : _basename(entity.path);
            final parts = relative.split('/');
            final groupPath = parts.length > 1
                ? '$root${Platform.pathSeparator}${parts.first}'
                : root;
            (grouped[groupPath] ??= <String>[]).add(entity.path);
          }
        } on FileSystemException catch (error) {
          scanErrors.add('No se pudo leer $root: ${error.message}');
        }
      }

      final result = <_LibraryGroup>[];
      final entries = grouped.entries.toList();
      // Resolver carátulas en lotes pequeños para limitar operaciones de disco.
      for (var offset = 0; offset < entries.length; offset += 8) {
        if (!mounted || generation != _scanGeneration) return;
        final batch = entries.skip(offset).take(8).toList();
        final resolved = await Future.wait(batch.map((entry) async {
          entry.value.sort((a, b) => _basename(a).toLowerCase().compareTo(_basename(b).toLowerCase()));
          String? cover;
          try {
            final manual = _covers[entry.key];
            final manualExists = manual != null && await File(manual).exists();
            cover = manualExists ? manual : await _findAutomaticCover(entry.key);
          } on FileSystemException {
            cover = null;
          }
          return _LibraryGroup(
            path: entry.key,
            title: _basename(entry.key),
            files: List.unmodifiable(entry.value),
            cover: cover,
          );
        }));
        result.addAll(resolved);
      }
      result.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      if (!mounted || generation != _scanGeneration) return;
      setState(() {
        _groups = result;
        _error = scanErrors.isEmpty ? null : scanErrors.take(3).join('\n');
      });
    } catch (error) {
      if (!mounted || generation != _scanGeneration) return;
      setState(() {
        _error = 'No se pudo completar la exploración: $error';
      });
    } finally {
      if (mounted && generation == _scanGeneration) {
        setState(() => _loading = false);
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
    if (query.isEmpty) return _groups;
    return _groups.where((group) =>
      group.title.toLowerCase().contains(query) ||
      group.files.any((file) => _basename(file).toLowerCase().contains(query))
    ).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final groups = _filtered;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Biblioteca multimedia'),
        actions: [
          IconButton(tooltip: 'Añadir carpeta', onPressed: _addFolder, icon: const Icon(Icons.create_new_folder_outlined)),
          IconButton(tooltip: 'Volver a explorar', onPressed: _scan, icon: const Icon(Icons.refresh_rounded)),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Buscar películas, series o episodios…',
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
          if (_roots.isNotEmpty)
            SizedBox(
              height: 42,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: _roots.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final root = _roots[index];
                  return FadeSlideIn(
                    key: ValueKey(root),
                    index: index,
                    from: const Offset(12, 0),
                    child: InputChip(
                    avatar: const Icon(Icons.folder_rounded, size: 18),
                    label: Text(_basename(root)),
                    onDeleted: () => _removeFolder(root),
                  ));
                },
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
                                      _roots.isEmpty
                                          ? 'Añade una carpeta para crear tu biblioteca'
                                          : 'No se encontraron archivos multimedia',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context).textTheme.titleLarge,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _roots.isEmpty
                                          ? 'XLC explorará las carpetas que elijas y agrupará los vídeos por carpeta.'
                                          : 'Comprueba que la carpeta contiene formatos compatibles o añade otra ubicación.',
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
                            return FadeSlideIn(
                              key: ValueKey(
                                  '${group.title}|${group.files.isEmpty ? '' : group.files.first}'),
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
                                                      _coverFallback(cs))
                                            else
                                              _coverFallback(cs),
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
                                              '${group.files.length} ${group.files.length == 1 ? 'elemento' : 'episodios / archivos'}',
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

  Widget _coverFallback(ColorScheme cs) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primaryContainer, cs.tertiaryContainer],
        ),
      ),
      child: Center(
        child: Icon(Icons.video_library_rounded, size: 58, color: cs.onPrimaryContainer),
      ),
    );
  }
}
