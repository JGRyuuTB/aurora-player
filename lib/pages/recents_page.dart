import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';

/// Contenido de la pestaña "Recientes" del panel lateral.
class RecentsPage extends StatelessWidget {
  const RecentsPage({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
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
                      style:
                          tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          children: [
            for (var i = 0; i < app.recents.length; i++)
              FadeSlideIn(
                key: ValueKey(app.recents[i]),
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
                      title: Text(fileNameOf(app.recents[i]),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(app.recents[i],
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Agregar a la lista',
                            icon: const Icon(Icons.playlist_add_rounded),
                            onPressed: () =>
                                app.openFiles([app.recents[i]], append: true),
                          ),
                          IconButton(
                            tooltip: 'Quitar del historial',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => app.removeRecent(app.recents[i]),
                          ),
                        ],
                      ),
                      onTap: () => app.openFile(app.recents[i]),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
