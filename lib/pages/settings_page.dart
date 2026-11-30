import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';

const _shortcuts = <(String, String)>[
  ('Espacio', 'Reproducir / pausar'),
  ('← →', 'Retroceder / adelantar 5 s'),
  ('Ctrl + ← →', 'Retroceder / adelantar 1 min'),
  ('↑ ↓', 'Subir / bajar volumen'),
  ('M', 'Silenciar'),
  ('N / P', 'Siguiente / anterior'),
  ('S', 'Detener'),
  ('L', 'Cambiar modo de repetición'),
  ('R', 'Aleatorio'),
  ('[ / ]', 'Velocidad más lenta / más rápida'),
  ('=', 'Velocidad normal'),
  ('F', 'Pantalla completa'),
  ('Esc', 'Salir de pantalla completa'),
  ('Ctrl + O', 'Abrir archivo(s)'),
  ('Ctrl + F', 'Abrir carpeta'),
  ('Ctrl + Mayús + O', 'Agregar a la lista'),
  ('Ctrl + L', 'Mostrar / ocultar lista'),
  ('Ctrl + H', 'Interfaz mínima'),
  ('Ctrl + P', 'Preferencias'),
  ('Ctrl + Q', 'Salir'),
];

Future<void> _animatedDialog(BuildContext context, Widget child) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (context, _, __) => Center(child: child),
    transitionBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
          child: SlideTransition(
            position: Tween<Offset>(
                    begin: const Offset(0, 0.04), end: Offset.zero)
                .animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

Widget _dialogShell(
    BuildContext context, String title, IconData icon, Widget body,
    {double width = 700, double height = 620}) {
  final cs = Theme.of(context).colorScheme;
  final tt = Theme.of(context).textTheme;
  return Dialog(
    backgroundColor: cs.surfaceContainerLow,
    clipBehavior: Clip.antiAlias,
    insetPadding: const EdgeInsets.all(24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    child: SizedBox(
      width: width,
      height: height,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 12, 8),
            child: Row(
              children: [
                Icon(icon, color: cs.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: tt.titleLarge)),
                IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    ),
  );
}

Future<void> showSettingsDialog(BuildContext context, AppState app) {
  return _animatedDialog(
    context,
    Builder(
      builder: (context) => _dialogShell(
        context,
        'Preferencias',
        Icons.tune_rounded,
        SettingsPage(app: app),
      ),
    ),
  );
}

Future<void> showShortcutsDialog(BuildContext context) {
  return _animatedDialog(
    context,
    Builder(
      builder: (context) => _dialogShell(
        context,
        'Atajos de teclado',
        Icons.keyboard_rounded,
        const ShortcutsList(),
        width: 560,
        height: 600,
      ),
    ),
  );
}

class ShortcutsList extends StatelessWidget {
  const ShortcutsList({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ColoredBox(
      color: cs.surfaceContainerLow,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          for (var i = 0; i < _shortcuts.length; i++)
            FadeSlideIn(
              index: i,
              from: const Offset(0, 14),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 170,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Chip(
                          label: Text(_shortcuts[i].$1),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(_shortcuts[i].$2)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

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
          final cards = <Widget>[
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
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 250),
                      opacity: app.useSystemAccent ? 0.4 : 1,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < kPalette.length; i++)
                            ChoiceChip(
                              avatar:
                                  CircleAvatar(backgroundColor: kPalette[i].$2),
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Video', style: tt.titleMedium),
                    const SizedBox(height: 12),
                    SegmentedButton<BoxFit>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: BoxFit.contain,
                          icon: Icon(Icons.fit_screen_rounded),
                          label: Text('Ajustar'),
                        ),
                        ButtonSegment(
                          value: BoxFit.cover,
                          icon: Icon(Icons.crop_free_rounded),
                          label: Text('Rellenar'),
                        ),
                        ButtonSegment(
                          value: BoxFit.fill,
                          icon: Icon(Icons.aspect_ratio_rounded),
                          label: Text('Estirar'),
                        ),
                      ],
                      selected: {app.fit},
                      onSelectionChanged: (s) => app.setFit(s.first),
                    ),
                    const SizedBox(height: 4),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Barra de progreso separada'),
                      subtitle: const Text(
                          'Muestra la barra de búsqueda en su propia tarjeta, aparte de los botones.'),
                      value: app.separateSeek,
                      onChanged: app.setSeparateSeek,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Mostrar la lista de reproducción'),
                      subtitle: const Text('Panel lateral con lista y recientes.'),
                      value: app.showPlaylist,
                      onChanged: app.setShowPlaylist,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Siempre visible'),
                      subtitle:
                          const Text('Mantiene la ventana por encima de las demás.'),
                      value: app.alwaysOnTop,
                      onChanged: (_) => app.toggleAlwaysOnTop(),
                    ),
                  ],
                ),
              ),
            ),
            Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                leading: const Icon(Icons.keyboard_rounded),
                title: const Text('Atajos de teclado'),
                subtitle: const Text('Ver todos los atajos disponibles'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showShortcutsDialog(context),
              ),
            ),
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
                  applicationVersion: '1.1.0',
                  applicationIcon: const Icon(Icons.movie_creation_rounded),
                ),
              ),
            ),
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              for (var i = 0; i < cards.length; i++)
                FadeSlideIn(
                  index: i,
                  from: const Offset(0, 18),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: cards[i],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
