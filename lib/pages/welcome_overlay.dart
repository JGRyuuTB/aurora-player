import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';

/// Asistente de primera ejecución: permite personalizar las preferencias
/// principales antes de entrar al reproductor.
class WelcomeOverlay extends StatefulWidget {
  const WelcomeOverlay({super.key, required this.app});
  final AppState app;

  @override
  State<WelcomeOverlay> createState() => _WelcomeOverlayState();
}

class _WelcomeOverlayState extends State<WelcomeOverlay> {
  static const _steps = 8;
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

  Widget _card(BuildContext context, int index, Widget child) => FadeSlideIn(
        index: index,
        from: const Offset(0, 16),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: child,
            ),
          ),
        ),
      );

  Widget _sectionTitle(BuildContext context, String title, String subtitle) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: tt.headlineSmall),
          const SizedBox(height: 4),
          Text(subtitle, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final last = _step == _steps - 1;
    final labels = [
      'Bienvenida', 'Motor', 'Apariencia', 'Interfaz', 'Audio',
      'Subtítulos', 'Biblioteca', 'Listo',
    ];
    return Material(
      color: cs.surface,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 940),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(30, 20, 30, 24),
              child: Column(
                children: [
                  Row(
                    children: [
                      const XlcLogo(size: 42),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('XLC M3 Player', style: tt.titleLarge),
                            Text('Configuración inicial · ${labels[_step]}',
                                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: app.finishWelcome,
                        child: const Text('Omitir configuración'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  M3LinearProgress(value: (_step + 1) / _steps, height: 10),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < _steps; i++)
                        Expanded(
                          child: AnimatedContainer(
                            duration: app.reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 220),
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: i <= _step ? cs.primary : cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: app.reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 320),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: Offset(0.06 * _dir, 0),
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
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: _step == 0 ? null : () => _go(-1),
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Atrás'),
                      ),
                      const Spacer(),
                      Text('${_step + 1} de $_steps',
                          style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: last ? app.finishWelcome : () => _go(1),
                        icon: Icon(last ? Icons.check_rounded : Icons.arrow_forward_rounded),
                        label: Text(last ? 'Guardar y empezar' : 'Continuar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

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
                const PulsingBadge(icon: Icons.tune_rounded, size: 112),
                const SizedBox(height: 18),
                Text('Tu reproductor, a tu manera', textAlign: TextAlign.center,
                    style: tt.headlineLarge),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Text(
                    'Configura el motor, el aspecto, los controles, el audio, los subtítulos y tu biblioteca. Cada cambio se guarda y podrás modificarlo cuando quieras desde Preferencias.',
                    textAlign: TextAlign.center,
                    style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    Chip(avatar: Icon(Icons.memory_rounded), label: Text('Motor')),
                    Chip(avatar: Icon(Icons.palette_outlined), label: Text('Apariencia')),
                    Chip(avatar: Icon(Icons.graphic_eq_rounded), label: Text('Audio')),
                    Chip(avatar: Icon(Icons.subtitles_rounded), label: Text('Subtítulos')),
                    Chip(avatar: Icon(Icons.video_library_outlined), label: Text('Biblioteca')),
                  ],
                ),
              ],
            ),
          ),
        );
      case 1:
        return ListView(
          key: const ValueKey('engine'),
          padding: const EdgeInsets.only(top: 8),
          children: [
            _sectionTitle(context, 'Motor y rendimiento',
                'Elige cómo se decodificarán y reproducirán tus archivos.'),
            _card(context, 0, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Motor de reproducción', style: tt.titleMedium),
                const SizedBox(height: 10),
                SegmentedButton<PlaybackEngine>(
                  expandedInsets: EdgeInsets.zero,
                  segments: const [
                    ButtonSegment(value: PlaybackEngine.vlc, icon: Icon(Icons.play_circle_outline), label: Text('VLC')),
                    ButtonSegment(value: PlaybackEngine.mpv, icon: Icon(Icons.movie_outlined), label: Text('MPV')),
                  ],
                  selected: {app.playbackEngine},
                  onSelectionChanged: (v) => app.setPlaybackEngine(v.first),
                ),
                const SizedBox(height: 8),
                Text(app.playbackEngine.description,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            )),
            _card(context, 1, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Perfil de rendimiento', style: tt.titleMedium),
                const SizedBox(height: 10),
                SegmentedButton<PlaybackProfile>(
                  expandedInsets: EdgeInsets.zero,
                  segments: const [
                    ButtonSegment(value: PlaybackProfile.batterySaver, icon: Icon(Icons.battery_saver_rounded), label: Text('Ahorro')),
                    ButtonSegment(value: PlaybackProfile.balanced, icon: Icon(Icons.balance_rounded), label: Text('Equilibrado')),
                    ButtonSegment(value: PlaybackProfile.performance, icon: Icon(Icons.speed_rounded), label: Text('Rendimiento')),
                  ],
                  selected: {app.performanceProfile},
                  onSelectionChanged: (v) => app.setPerformanceProfile(v.first),
                ),
                const SizedBox(height: 8),
                Text(app.performanceProfile.description,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            )),
          ],
        );
      case 2:
        return ListView(
          key: const ValueKey('appearance'),
          padding: const EdgeInsets.only(top: 8),
          children: [
            _sectionTitle(context, 'Apariencia',
                'Personaliza los colores y el tema general de la aplicación.'),
            _card(context, 0, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tema', style: tt.titleMedium),
                const SizedBox(height: 10),
                SegmentedButton<ThemeMode>(
                  expandedInsets: EdgeInsets.zero,
                  segments: const [
                    ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_rounded), label: Text('Sistema')),
                    ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded), label: Text('Claro')),
                    ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded), label: Text('Oscuro')),
                  ],
                  selected: {app.themeMode},
                  onSelectionChanged: (v) => app.setThemeMode(v.first),
                ),
              ],
            )),
            _card(context, 1, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Color de acento', style: tt.titleMedium),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Usar el color de Windows'),
                  subtitle: const Text('Adapta la interfaz al color de acento del sistema.'),
                  value: app.useSystemAccent,
                  onChanged: app.setSystemAccent,
                ),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: app.useSystemAccent ? 0.4 : 1,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < kPalette.length; i++)
                        ChoiceChip(
                          avatar: CircleAvatar(backgroundColor: kPalette[i].$2),
                          label: Text(kPalette[i].$1),
                          selected: app.paletteIndex == i,
                          onSelected: app.useSystemAccent ? null : (_) => app.setPalette(i),
                        ),
                    ],
                  ),
                ),
              ],
            )),
          ],
        );
      case 3:
        return ListView(
          key: const ValueKey('interface'),
          padding: const EdgeInsets.only(top: 8),
          children: [
            _sectionTitle(context, 'Interfaz y vídeo',
                'Decide cómo se muestra el vídeo y dónde estarán los controles.'),
            _card(context, 0, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ajuste del vídeo', style: tt.titleMedium),
                const SizedBox(height: 10),
                SegmentedButton<BoxFit>(
                  expandedInsets: EdgeInsets.zero,
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: BoxFit.contain, icon: Icon(Icons.fit_screen_rounded), label: Text('Ajustar')),
                    ButtonSegment(value: BoxFit.cover, icon: Icon(Icons.crop_free_rounded), label: Text('Rellenar')),
                    ButtonSegment(value: BoxFit.fill, icon: Icon(Icons.aspect_ratio_rounded), label: Text('Estirar')),
                  ],
                  selected: {app.fit},
                  onSelectionChanged: (v) => app.setFit(v.first),
                ),
              ],
            )),
            _card(context, 1, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Barra de controles', style: tt.titleMedium),
                const SizedBox(height: 10),
                SegmentedButton<bool>(
                  expandedInsets: EdgeInsets.zero,
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, icon: Icon(Icons.picture_in_picture_alt_rounded), label: Text('Flotante')),
                    ButtonSegment(value: false, icon: Icon(Icons.call_to_action_rounded), label: Text('Inferior')),
                  ],
                  selected: {app.floatingBar},
                  onSelectionChanged: (v) => app.setFloatingBar(v.first),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Barras compactas'),
                  subtitle: const Text('Reduce el espacio ocupado por los controles.'),
                  value: app.compactBars,
                  onChanged: app.setCompactBars,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Barra de progreso separada'),
                  value: app.separateSeek,
                  onChanged: app.setSeparateSeek,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostrar lista de reproducción'),
                  value: app.showPlaylist,
                  onChanged: app.setShowPlaylist,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mantener ventana siempre visible'),
                  value: app.alwaysOnTop,
                  onChanged: (_) => app.toggleAlwaysOnTop(),
                ),
              ],
            )),
            _card(context, 2, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Estilo de la barra de progreso', style: tt.titleMedium),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final style in ProgressStyle.values)
                      ChoiceChip(
                        label: Text(style.label),
                        selected: app.progressStyle == style,
                        onSelected: (_) => app.setProgressStyle(style),
                      ),
                  ],
                ),
              ],
            )),
          ],
        );
      case 4:
        return ListView(
          key: const ValueKey('audio'),
          padding: const EdgeInsets.only(top: 8),
          children: [
            _sectionTitle(context, 'Audio',
                'Ajusta el volumen inicial y el tono de reproducción.'),
            _card(context, 0, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.volume_up_rounded),
                    const SizedBox(width: 10),
                    Text('Volumen inicial', style: tt.titleMedium),
                    const Spacer(),
                    Text('${app.volume.round()} %', style: tt.titleMedium),
                  ],
                ),
                Slider(
                  min: 0,
                  max: 100,
                  divisions: 100,
                  value: app.volume,
                  label: '${app.volume.round()} %',
                  onChanged: app.setVolume,
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    Text('Tono de audio', style: tt.titleMedium),
                    const Spacer(),
                    Text('${app.audioPitch.toStringAsFixed(2)}×'),
                  ],
                ),
                Slider(
                  min: 0.5,
                  max: 2,
                  divisions: 30,
                  value: app.audioPitch,
                  label: '${app.audioPitch.toStringAsFixed(2)}×',
                  onChanged: app.setAudioPitch,
                ),
                Text('1.00× mantiene el tono normal. El ajuste de tono puede depender del motor.',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            )),
          ],
        );
      case 5:
        return ListView(
          key: const ValueKey('subtitles'),
          padding: const EdgeInsets.only(top: 8),
          children: [
            _sectionTitle(context, 'Subtítulos',
                'Define cómo se verán los subtítulos cuando estén disponibles.'),
            _card(context, 0, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Tamaño de letra', style: tt.titleMedium),
                    const Spacer(),
                    Text('${app.subtitleFontSize.round()} px'),
                  ],
                ),
                Slider(
                  min: 14,
                  max: 40,
                  divisions: 13,
                  value: app.subtitleFontSize,
                  label: '${app.subtitleFontSize.round()} px',
                  onChanged: app.setSubtitleFontSize,
                ),
                const SizedBox(height: 8),
                Text('Color del texto', style: tt.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in const [
                      (0xFFFFFFFF, 'Blanco'), (0xFFFFEB3B, 'Amarillo'),
                      (0xFF80D8FF, 'Celeste'), (0xFFFFAB91, 'Coral'),
                    ])
                      ChoiceChip(
                        avatar: CircleAvatar(backgroundColor: Color(entry.$1)),
                        label: Text(entry.$2),
                        selected: app.subtitleTextColor == entry.$1,
                        onSelected: (_) => app.setSubtitleTextColor(entry.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Fondo del subtítulo', style: tt.titleSmall),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  expandedInsets: EdgeInsets.zero,
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0x00000000, label: Text('Ninguno')),
                    ButtonSegment(value: 0x66000000, label: Text('Suave')),
                    ButtonSegment(value: 0xAA000000, label: Text('Oscuro')),
                  ],
                  selected: {app.subtitleBackgroundColor},
                  onSelectionChanged: (v) => app.setSubtitleBackgroundColor(v.first),
                ),
              ],
            )),
          ],
        );
      case 6:
        return ListView(
          key: const ValueKey('library'),
          padding: const EdgeInsets.only(top: 8),
          children: [
            _sectionTitle(context, 'Biblioteca y preferencias',
                'Configura qué recordar y cómo se comportará la aplicación.'),
            _card(context, 0, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Activar biblioteca multimedia'),
                  subtitle: const Text('Habilita la vista de carátulas y colecciones.'),
                  value: app.libraryEnabled,
                  onChanged: app.setLibraryEnabled,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Explorar subcarpetas'),
                  subtitle: const Text('Incluye carpetas internas al explorar una carpeta.'),
                  value: app.recursiveFolderScan,
                  onChanged: app.setRecursiveFolderScan,
                ),
              ],
            )),
            _card(context, 1, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Recordar lista de reproducción'),
                  subtitle: const Text('Restaura la lista al volver a abrir la app.'),
                  value: app.rememberPlaylist,
                  onChanged: app.setRememberPlaylist,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reanudar desde la última posición'),
                  subtitle: const Text('Continúa desde el punto donde dejaste el vídeo.'),
                  value: app.resumePlayback,
                  onChanged: app.rememberPlaylist ? app.setResumePlayback : null,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Buscar actualizaciones al iniciar'),
                  subtitle: const Text('Te avisa cuando haya una versión nueva.'),
                  value: app.autoUpdate,
                  onChanged: app.setAutoUpdate,
                ),
              ],
            )),
            _card(context, 2, Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Asociaciones de archivos', style: tt.titleMedium),
                const SizedBox(height: 6),
                Text('Windows requiere que confirmes manualmente la aplicación predeterminada.',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: app.openDefaultApps,
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('Elegir XLC como reproductor predeterminado'),
                ),
              ],
            )),
          ],
        );
      default:
        return Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FadeSlideIn(
                  from: const Offset(0, 16),
                  child: Icon(Icons.check_circle_rounded, size: 100, color: cs.primary),
                ),
                const SizedBox(height: 16),
                Text('¡Todo a tu gusto!', style: tt.headlineLarge, textAlign: TextAlign.center),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Text(
                    'Tus preferencias ya están guardadas. Puedes volver a este asistente o cambiar cualquier ajuste desde Herramientas → Preferencias.',
                    textAlign: TextAlign.center,
                    style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: 20),
                const Chip(avatar: Icon(Icons.verified_rounded), label: Text('Configuración guardada automáticamente')),
              ],
            ),
          ),
        );
    }
  }
}
