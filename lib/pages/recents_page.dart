import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';

/// Contenido de la pestaña "Recientes" del panel lateral con búsqueda y fechas.
class RecentsPage extends StatefulWidget {
  const RecentsPage({super.key, required this.app});
  final AppState app;

  @override
  State<RecentsPage> createState() => _RecentsPageState();
}

class _RecentsPageState extends State<RecentsPage> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _dateLabel(int? ts) {
    if (ts == null) return 'Anteriores';
    final dt = DateTime.fromMillisecondsSinceEpoch(ts);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return 'Hoy';
    if (diff == 1) return 'Ayer';
    if (diff <= 7) return 'Esta semana';
    return 'Anteriores';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final app = widget.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        if (app.recents.isEmpty) {
          return Center(
            child: FadeSlideIn(
              from: const Offset(0, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history_rounded, size: 52, color: cs.outline),
                  const SizedBox(height: 12),
                  Text('Aún no has reproducido nada', style: tt.titleMedium),
                  const SizedBox(height: 6),
                  Text('Los archivos que abras aparecerán aquí.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          );
        }

        final query = _search.text.trim().toLowerCase();
        final filtered = [
          for (final r in app.recents)
            if (query.isEmpty ||
                fileNameOf(r).toLowerCase().contains(query) ||
                r.toLowerCase().contains(query))
              r,
        ];

        final grouped = <String, List<String>>{};
        for (final r in filtered) {
          final label = _dateLabel(app.recentTimestamps[r]);
          (grouped[label] ??= <String>[]).add(r);
        }
        const order = ['Hoy', 'Ayer', 'Esta semana', 'Anteriores'];

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Buscar en recientes…',
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 16),
                          onPressed: () {
                            _search.clear();
                            setState(() {});
                          },
                        ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                children: [
                  for (final group in order)
                    if (grouped[group]?.isNotEmpty ?? false) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
                        child: Text(group,
                            style: tt.labelMedium?.copyWith(color: cs.primary)),
                      ),
                      for (var i = 0; i < grouped[group]!.length; i++)
                        FadeSlideIn(
                          key: ValueKey(grouped[group]![i]),
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Material(
                              color: cs.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(16),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 16,
                                  backgroundColor: cs.primaryContainer,
                                  foregroundColor: cs.onPrimaryContainer,
                                  child: const Icon(Icons.play_arrow_rounded, size: 18),
                                ),
                                title: Text(fileNameOf(grouped[group]![i]),
                                    maxLines: 1, overflow: TextOverflow.ellipsis),
                                subtitle: Text(grouped[group]![i],
                                    maxLines: 1, overflow: TextOverflow.ellipsis),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Agregar a la lista',
                                      icon: const Icon(Icons.playlist_add_rounded),
                                      onPressed: () => app.openFiles(
                                          [grouped[group]![i]],
                                          append: true),
                                    ),
                                    IconButton(
                                      tooltip: 'Quitar del historial',
                                      icon: const Icon(Icons.close_rounded),
                                      onPressed: () =>
                                          app.removeRecent(grouped[group]![i]),
                                    ),
                                  ],
                                ),
                                onTap: () => app.openFile(grouped[group]![i]),
                              ),
                            ),
                          ),
                        ),
                    ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
