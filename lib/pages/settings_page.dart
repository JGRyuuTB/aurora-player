import 'package:flutter/material.dart';

import '../app_state.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.app});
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
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text('Ajustes', style: tt.headlineSmall),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tema', style: tt.titleMedium),
                      const SizedBox(height: 12),
                      SegmentedButton<ThemeMode>(
                        showSelectedIcon: true,
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_rounded),
                            label: Text('Sistema'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_rounded),
                            label: Text('Claro'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_rounded),
                            label: Text('Oscuro'),
                          ),
                        ],
                        selected: {app.themeMode},
                        onSelectionChanged: (s) => app.setThemeMode(s.first),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Color', style: tt.titleMedium),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Usar el color de acento de Windows'),
                        subtitle: const Text(
                            'Material You: la app adopta el color de tu sistema.'),
                        value: app.useSystemAccent,
                        onChanged: app.setSystemAccent,
                      ),
                      const SizedBox(height: 8),
                      Opacity(
                        opacity: app.useSystemAccent ? 0.4 : 1,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < kPalette.length; i++)
                              ChoiceChip(
                                avatar: CircleAvatar(
                                    backgroundColor: kPalette[i].$2),
                                label: Text(kPalette[i].$1),
                                selected: app.paletteIndex == i,
                                onSelected: app.useSystemAccent
                                    ? null
                                    : (_) => app.setPalette(i),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Atajos de teclado', style: tt.titleMedium),
                      const SizedBox(height: 12),
                      for (final (k, d) in const [
                        ('Espacio', 'Reproducir / pausar'),
                        ('← →', 'Retroceder / adelantar 5 s'),
                        ('↑ ↓', 'Subir / bajar volumen'),
                        ('M', 'Silenciar'),
                        ('F', 'Pantalla completa'),
                        ('Esc', 'Salir de pantalla completa'),
                        ('Ctrl + O', 'Abrir video'),
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 110,
                                child: Chip(
                                  label: Text(k),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(d),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('Acerca de Aurora Player'),
                  subtitle: const Text('Flutter · Material 3 · libmpv (media_kit)'),
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: 'Aurora Player',
                    applicationVersion: '1.0.0',
                    applicationIcon: const Icon(Icons.movie_creation_rounded),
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
