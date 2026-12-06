import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';
import 'recents_page.dart';

/// Panel lateral estilo VLC: lista de reproducción + recientes.
class PlaylistPanel extends StatefulWidget {
  const PlaylistPanel({super.key, required this.app});
  final AppState app;

  @override
  State<PlaylistPanel> createState() => _PlaylistPanelState();
}

class _PlaylistPanelState extends State<PlaylistPanel> {
  int _tab = 0;
  final TextEditingController _filterCtrl = TextEditingController();
  AppState get app => widget.app;

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border(left: BorderSide(color: cs.outlineVariant)),
      ),
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
                child: Row(
                  children: [
                    Icon(Icons.queue_music_rounded, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Lista de reproducción',
                          style: tt.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ),
                    IconButton(
                      tooltip: 'Cerrar (Ctrl+L)',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => app.setShowPlaylist(false),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: 0,
                        icon: const Icon(Icons.queue_music_rounded),
                        label: Text('Lista (${app.playlist.length})'),
                      ),
                      const ButtonSegment(
                        value: 1,
                        icon: Icon(Icons.history_rounded),
                        label: Text('Recientes'),
                      ),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => setState(() => _tab = s.first),
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: app.reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 250),
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: SizeTransition(sizeFactor: a, child: c),
                ),
                child: Padding(
                  key: ValueKey(_tab),
                  padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
                  child: Row(
                    children: _tab == 0
                        ? [
                            FilledButton.tonalIcon(
                              onPressed: app.pickAndAdd,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Agregar'),
                            ),
                            IconButton(
                              tooltip: 'Agregar carpeta',
                              icon: const Icon(Icons.create_new_folder_rounded),
                              onPressed: app.pickFolderAndAdd,
                            ),
                            IconButton(
                              tooltip: 'Importar .m3u/.m3u8',
                              icon: const Icon(Icons.playlist_play_rounded),
                              onPressed: app.importM3u,
                            ),
                            IconButton(
                              tooltip: 'Guardar .m3u8',
                              icon: const Icon(Icons.save_alt_rounded),
                              onPressed: app.playlist.isEmpty ? null : app.exportM3u,
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Vaciar lista',
                              icon: const Icon(Icons.delete_sweep_rounded),
                              onPressed:
                                  app.playlist.isEmpty ? null : app.clearPlaylist,
                            ),
                          ]
                        : [
                            const Spacer(),
                            TextButton.icon(
                              onPressed: app.recents.isEmpty
                                  ? null
                                  : () {
                                      app.clearRecents();
                                      app.toast('Historial borrado');
                                    },
                              icon: const Icon(Icons.delete_sweep_rounded),
                              label: const Text('Borrar historial'),
                            ),
                          ],
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: app.reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween<Offset>(
                              begin: const Offset(0.06, 0), end: Offset.zero)
                          .animate(a),
                      child: c,
                    ),
                  ),
                  child: _tab == 0
                      ? KeyedSubtree(
                          key: const ValueKey('list'), child: _list(context))
                      : KeyedSubtree(
                          key: const ValueKey('recents'),
                          child: RecentsPage(app: app)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _list(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    if (app.playlist.isEmpty) {
      return Center(
        child: FadeSlideIn(
          from: const Offset(0, 16),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.playlist_play_rounded, size: 56, color: cs.outline),
                const SizedBox(height: 12),
                Text('La lista está vacía', style: tt.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'Agrega archivos o arrástralos a la ventana.',
                  textAlign: TextAlign.center,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final query = _filterCtrl.text.trim().toLowerCase();
    final indices = [
      for (var i = 0; i < app.playlist.length; i++)
        if (query.isEmpty || fileNameOf(app.playlist[i]).toLowerCase().contains(query)) i,
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: TextField(
            controller: _filterCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Filtrar lista…',
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              suffixIcon: _filterCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: () {
                        _filterCtrl.clear();
                        setState(() {});
                      },
                    ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        Expanded(
          child: query.isNotEmpty
              ? ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  itemCount: indices.length,
                  itemBuilder: (context, idx) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: _tile(context, indices[idx]),
                  ),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  buildDefaultDragHandles: false,
                  itemCount: app.playlist.length,
                  onReorder: app.reorderPlaylist,
                  itemBuilder: (context, i) => FadeSlideIn(
                    key: ValueKey('pl-${app.playlist[i]}-$i'),
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: _tile(context, i),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, int i) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final path = app.playlist[i];
    final current = app.currentPath != null && i == app.index;
    return Material(
      color: current ? cs.secondaryContainer : Colors.transparent,
      animationDuration: app.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 280),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        dense: true,
        leading: ReorderableDragStartListener(
          index: i,
          child: MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: SizedBox(
              width: 32,
              child: Center(
                child: current
                    ? EqualizerBars(
                        animating: app.playing, color: cs.onSecondaryContainer)
                    : Text('${i + 1}',
                        style:
                            tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
              ),
            ),
          ),
        ),
        title: Text(
          fileNameOf(path),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: current
              ? tt.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600, color: cs.onSecondaryContainer)
              : tt.bodyMedium,
        ),
        trailing: IconButton(
          tooltip: 'Quitar de la lista',
          icon: const Icon(Icons.close_rounded, size: 20),
          onPressed: () => app.removeFromPlaylist(i),
        ),
        onTap: () => app.playIndex(i),
      ),
    );
  }
}
