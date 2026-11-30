import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';

/// Asistente de bienvenida: configura la app paso a paso.
class WelcomeOverlay extends StatefulWidget {
  const WelcomeOverlay({super.key, required this.app});
  final AppState app;

  @override
  State<WelcomeOverlay> createState() => _WelcomeOverlayState();
}

class _WelcomeOverlayState extends State<WelcomeOverlay> {
  static const _steps = 5;
  int _step = 0;
  int _dir = 1;

  AppState get app => widget.app;

  void _go(int delta) {
    final next = (_step + delta).clamp(0, _steps - 1).toInt();
    if (next == _step) return;
    setState(() {
      _dir = delta;
      _step = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final last = _step == _steps - 1;
    return Material(
      color: cs.surface,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 24, 32, 28),
            child: Column(
              children: [
                Row(
                  children: [
                    const XlcLogo(size: 40),
                    const SizedBox(width: 12),
                    Text('XLC M3 Player', style: tt.titleLarge),
                    const Spacer(),
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: last ? 0 : 1,
                      child: TextButton(
                        onPressed: last ? null : app.finishWelcome,
                        child: const Text('Omitir'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                M3LinearProgress(value: (_step + 1) / _steps, height: 12),
                const SizedBox(height: 8),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 380),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(0.08 * _dir, 0),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_step),
                      child: ListenableBuilder(
                        listenable: app,
                        builder: (context, _) => _page(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: _step == 0 ? 0 : 1,
                      child: TextButton.icon(
                        onPressed: _step == 0 ? null : () => _go(-1),
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Atrás'),
                      ),
                    ),
                    const Spacer(),
                    Text('${_step + 1} / $_steps',
                        style: tt.labelLarge
                            ?.copyWith(color: cs.onSurfaceVariant)),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: last ? app.finishWelcome : () => _go(1),
                      icon: Icon(last
                          ? Icons.check_rounded
                          : Icons.arrow_forward_rounded),
                      label: Text(last
                          ? 'Empezar a usar'
                          : (_step == 0 ? 'Comenzar' : 'Siguiente')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, int i, Widget child) => FadeSlideIn(
        index: i,
        from: const Offset(0, 18),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            child: Padding(padding: const EdgeInsets.all(20), child: child),
          ),
        ),
      );

  Widget _page(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    switch (_step) {
      case 0:
        return Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const PulsingBadge(icon: Icons.play_arrow_rounded, size: 120),
                const SizedBox(height: 8),
                FadeSlideIn(
                  index: 1,
                  from: const Offset(0, 18),
                  child: Text('Te damos la bienvenida', style: tt.headlineLarge),
                ),
                const SizedBox(height: 10),
                FadeSlideIn(
                  index: 2,
                  from: const Offset(0, 18),
                  child: Text(
                    'Vamos a dejar XLC M3 Player a tu gusto en unos pasos:\napariencia, reproducción y reproductor predeterminado.',
                    textAlign: TextAlign.center,
                    style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        );
      case 1:
        return ListView(
          padding: const EdgeInsets.only(top: 12),
          children: [
            Text('Apariencia', style: tt.headlineSmall),
            const SizedBox(height: 12),
            _card(
              context,
              0,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tema', style: tt.titleMedium),
                  const SizedBox(height: 12),
                  SegmentedButton<ThemeMode>(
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
            _card(
              context,
              1,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Color', style: tt.titleMedium),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Usar el color de acento de Windows'),
                    value: app.useSystemAccent,
                    onChanged: app.setSystemAccent,
                  ),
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
          ],
        );
      case 2:
        return ListView(
          padding: const EdgeInsets.only(top: 12),
          children: [
            Text('Reproducción', style: tt.headlineSmall),
            const SizedBox(height: 12),
            _card(
              context,
              0,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ajuste del video', style: tt.titleMedium),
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
                ],
              ),
            ),
            _card(
              context,
              1,
              Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Barra de progreso separada'),
                    subtitle: const Text(
                        'La barra de búsqueda va en su propia tarjeta.'),
                    value: app.separateSeek,
                    onChanged: app.setSeparateSeek,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mostrar la lista de reproducción'),
                    value: app.showPlaylist,
                    onChanged: app.setShowPlaylist,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Barra flotante sobre el video'),
                    subtitle: const Text(
                        'Desactívala para usar la barra fija inferior.'),
                    value: app.floatingBar,
                    onChanged: app.setFloatingBar,
                  ),
                ],
              ),
            ),
          ],
        );
      case 3:
        return ListView(
          padding: const EdgeInsets.only(top: 12),
          children: [
            Text('Reproductor predeterminado', style: tt.headlineSmall),
            const SizedBox(height: 12),
            _card(
              context,
              0,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline_rounded, color: cs.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Windows no permite que una app se ponga sola como predeterminada. Pulsa el botón y, en la lista, elige XLC M3 Player para video y audio.',
                          style: tt.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: app.openDefaultApps,
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('Abrir aplicaciones predeterminadas'),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in const [
                        'MP4', 'MKV', 'AVI', 'WEBM', 'MOV', 'MP3', 'FLAC',
                      ])
                        Chip(
                          label: Text(e),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            _card(
              context,
              1,
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Buscar actualizaciones al iniciar'),
                subtitle:
                    const Text('Te avisa cuando haya una versión nueva en GitHub.'),
                value: app.autoUpdate,
                onChanged: app.setAutoUpdate,
              ),
            ),
          ],
        );
      default:
        return Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FadeSlideIn(
                  from: const Offset(0, 18),
                  child: Icon(Icons.check_circle_rounded,
                      size: 96, color: cs.primary),
                ),
                const SizedBox(height: 16),
                FadeSlideIn(
                  index: 1,
                  from: const Offset(0, 18),
                  child: Text('Todo listo', style: tt.headlineLarge),
                ),
                const SizedBox(height: 10),
                FadeSlideIn(
                  index: 2,
                  from: const Offset(0, 18),
                  child: Text(
                    'Puedes cambiar cualquier opción después en\nHerramientas → Preferencias.',
                    textAlign: TextAlign.center,
                    style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }
}
