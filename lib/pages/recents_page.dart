import 'package:flutter/material.dart';

import '../app_state.dart';

class RecentsPage extends StatelessWidget {
  const RecentsPage({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return ColoredBox(
      color: cs.surfaceContainerLow,
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          if (app.recents.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history_rounded, size: 56, color: cs.outline),
                  const SizedBox(height: 16),
                  Text('Aún no has reproducido nada', style: tt.titleLarge),
                  const SizedBox(height: 8),
                  Text('Los videos que abras aparecerán aquí.',
                      style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 20),
                  FilledButton.tonalIcon(
                    onPressed: app.pickAndOpen,
                    icon: const Icon(Icons.folder_open_rounded),
                    label: const Text('Abrir video'),
                  ),
                ],
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Row(
                children: [
                  Expanded(child: Text('Recientes', style: tt.headlineSmall)),
                  TextButton.icon(
                    onPressed: () async {
                      await app.clearRecents();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Historial borrado')),
                        );
                      }
                    },
                    icon: const Icon(Icons.delete_sweep_rounded),
                    label: const Text('Borrar historial'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final path in app.recents)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      leading: CircleAvatar(
                        backgroundColor: cs.primaryContainer,
                        foregroundColor: cs.onPrimaryContainer,
                        child: const Icon(Icons.play_arrow_rounded),
                      ),
                      title: Text(fileNameOf(path),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(path,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        tooltip: 'Quitar de la lista',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => app.removeRecent(path),
                      ),
                      onTap: () => app.openFile(path),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
