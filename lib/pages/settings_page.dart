import 'package:flutter/material.dart';

import '../app_state.dart';
import '../updater.dart';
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

Future<void> showXlcDialog(BuildContext context, Widget child) {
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

Widget xlcDialogShell(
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
  return showXlcDialog(
    context,
    Builder(
      builder: (context) => xlcDialogShell(
        context,
        'Preferencias',
        Icons.tune_rounded,
        SettingsPage(app: app),
      ),
    ),
  );
}

Future<void> showShortcutsDialog(BuildContext context) {
  return showXlcDialog(
    context,
    Builder(
      builder: (context) => xlcDialogShell(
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

class _EngineStatusRow extends StatelessWidget {
  const _EngineStatusRow({
    required this.icon,
    required this.name,
    required this.status,
    required this.active,
  });

  final IconData icon;
  final String name;
  final String status;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isOff = status == 'Apagado';
    final color = isOff ? cs.onSurfaceVariant : (active ? cs.primary : cs.tertiary);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(name, style: Theme.of(context).textTheme.bodyMedium)),
          Text(
            status,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            isOff ? Icons.power_settings_new_rounded : Icons.check_circle_rounded,
            size: 16,
            color: color,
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
                    Text('Idioma de la aplicación', style: tt.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Elige el idioma de la interfaz. «Automático» utiliza el idioma configurado en Windows.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: app.languageCode,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.translate_rounded),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'system', child: Text('Automático (Windows)')),
                        DropdownMenuItem(value: 'es', child: Text('Español')),
                        DropdownMenuItem(value: 'en', child: Text('English')),
                        DropdownMenuItem(value: 'pt', child: Text('Português')),
                        DropdownMenuItem(value: 'fr', child: Text('Français')),
                        DropdownMenuItem(value: 'de', child: Text('Deutsch')),
                        DropdownMenuItem(value: 'it', child: Text('Italiano')),
                        DropdownMenuItem(value: 'nl', child: Text('Nederlands')),
                        DropdownMenuItem(value: 'ru', child: Text('Русский')),
                        DropdownMenuItem(value: 'uk', child: Text('Українська')),
                        DropdownMenuItem(value: 'zh', child: Text('简体中文')),
                        DropdownMenuItem(value: 'zh_TW', child: Text('繁體中文')),
                        DropdownMenuItem(value: 'ja', child: Text('日本語')),
                        DropdownMenuItem(value: 'ko', child: Text('한국어')),
                        DropdownMenuItem(value: 'ar', child: Text('العربية')),
                        DropdownMenuItem(value: 'hi', child: Text('हिन्दी')),
                        DropdownMenuItem(value: 'tr', child: Text('Türkçe')),
                        DropdownMenuItem(value: 'pl', child: Text('Polski')),
                        DropdownMenuItem(value: 'id', child: Text('Bahasa Indonesia')),
                        DropdownMenuItem(value: 'vi', child: Text('Tiếng Việt')),
                      ],
                      onChanged: (value) {
                        if (value != null) app.setLanguageCode(value);
                      },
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
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Text(
                'BARRA DE PROGRESO',
                style: tt.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
            ),
            _ProgressStyleCard(app: app),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Motor de reproducción', style: tt.titleMedium),
                    const SizedBox(height: 6),
                    Text('VLC es el motor predeterminado; MPV sigue disponible como alternativa.', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 12),
                    SegmentedButton<PlaybackEngine>(
                      segments: const [
                        ButtonSegment(value: PlaybackEngine.vlc, label: Text('VLC')),
                        ButtonSegment(value: PlaybackEngine.mpv, label: Text('MPV')),
                      ],
                      selected: {app.playbackEngine},
                      onSelectionChanged: (values) => app.setPlaybackEngine(values.first),
                    ),
                    const SizedBox(height: 8),
                    Text(app.playbackEngine.description, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    const SizedBox(height: 8),
                    Text('Estado de los motores', style: tt.titleSmall),
                    const SizedBox(height: 6),
                    _EngineStatusRow(
                      icon: Icons.movie_rounded,
                      name: 'VLC (libVLC)',
                      status: app.engineRuntimeStatus(PlaybackEngine.vlc),
                      active: app.isVlcEngine,
                    ),
                    _EngineStatusRow(
                      icon: Icons.play_circle_outline_rounded,
                      name: 'MPV (libmpv)',
                      status: app.engineRuntimeStatus(PlaybackEngine.mpv),
                      active: !app.isVlcEngine,
                    ),
                    const Divider(height: 28),
                    Text('Rendimiento y consumo', style: tt.titleMedium),
                    const SizedBox(height: 6),
                    Text('Elige cómo administrar la caché y las animaciones. La calidad y los fotogramas del vídeo se mantienen.', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 12),
                    SegmentedButton<PlaybackProfile>(
                      showSelectedIcon: true,
                      segments: const [
                        ButtonSegment(value: PlaybackProfile.batterySaver, icon: Icon(Icons.battery_saver_rounded), label: Text('Ahorro')),
                        ButtonSegment(value: PlaybackProfile.balanced, icon: Icon(Icons.balance_rounded), label: Text('Equilibrado')),
                        ButtonSegment(value: PlaybackProfile.performance, icon: Icon(Icons.speed_rounded), label: Text('Rendimiento')),
                      ],
                      selected: {app.performanceProfile},
                      onSelectionChanged: (values) => app.setPerformanceProfile(values.first),
                    ),
                    const SizedBox(height: 8),
                    Text(app.performanceProfile.description, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    Text('Diagnóstico de reproducción', style: tt.titleSmall),
                    const SizedBox(height: 6),
                    Builder(builder: (context) {
                      if (app.isVlcEngine) {
                        final state = app.vlcController.value;
                        return Text('Motor: VLC\nEstado: ' + state.state.toString() + '\nPosición: ' + state.position.inSeconds.toString() + ' s\nDuración: ' + state.duration.inSeconds.toString() + ' s', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant));
                      }
                      final state = app.player.state;
                      final resolution = state.width != null && state.height != null ? state.width.toString() + ' × ' + state.height.toString() : 'Sin vídeo activo';
                      return StreamBuilder<Duration>(
                        stream: app.player.stream.buffer,
                        initialData: state.buffer,
                        builder: (context, snapshot) {
                          final buffer = snapshot.data ?? Duration.zero;
                          return Text('Resolución: ' + resolution + '\nBúfer: ' + buffer.inSeconds.toString() + 's\nAudio: ' + (state.audioParams.sampleRate?.toString() ?? '—') + ' Hz · ' + (state.audioParams.channels ?? '—') + ' canales\nBitrate de audio: ' + (state.audioBitrate?.toStringAsFixed(0) ?? '—') + ' kb/s', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant));
                        },
                      );
                    }),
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
                    const SizedBox(height: 16),
                    Text('Barra de controles', style: tt.titleSmall),
                    const SizedBox(height: 8),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.picture_in_picture_alt_rounded),
                          label: Text('Barra flotante sobre el video'),
                        ),
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.call_to_action_rounded),
                          label: Text('Barra fija inferior'),
                        ),
                      ],
                      selected: {app.floatingBar},
                      onSelectionChanged: (s) => app.setFloatingBar(s.first),
                    ),
                    const SizedBox(height: 4),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Barras compactas'),
                      subtitle: const Text(
                          'Reduce la altura de las barras superior e inferior para dejar más área al video.'),
                      value: app.compactBars,
                      onChanged: app.setCompactBars,
                    ),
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
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Audio', style: tt.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Ajusta el tono sin cambiar la velocidad de reproducción.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(child: Text('Tono')),
                        Text('${app.audioPitch.toStringAsFixed(2)}×'),
                      ],
                    ),
                    Slider(
                      min: 0.5,
                      max: 2.0,
                      divisions: 30,
                      value: app.audioPitch,
                      label: '${app.audioPitch.toStringAsFixed(2)}×',
                      onChanged: app.setAudioPitch,
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => app.setAudioPitch(1.0),
                        icon: const Icon(Icons.restart_alt_rounded),
                        label: const Text('Restablecer tono'),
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
                    Text('Subtítulos', style: tt.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Personaliza la apariencia de los subtítulos en pantalla.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(child: Text('Tamaño de texto')),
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
                      spacing: 10,
                      children: [
                        for (final color in <int>[
                          0xFFFFFFFF, 0xFFFFEB3B, 0xFF80D8FF, 0xFFFFAB91,
                        ])
                          ChoiceChip(
                            avatar: CircleAvatar(backgroundColor: Color(color)),
                            label: Text(color == 0xFFFFFFFF ? 'Blanco' : color == 0xFFFFEB3B ? 'Amarillo' : color == 0xFF80D8FF ? 'Celeste' : 'Coral'),
                            selected: app.subtitleTextColor == color,
                            onSelected: (_) => app.setSubtitleTextColor(color),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('Fondo del subtítulo', style: tt.titleSmall),
                    const SizedBox(height: 8),
                    SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 0x00000000, label: Text('Ninguno')),
                        ButtonSegment(value: 0x66000000, label: Text('Suave')),
                        ButtonSegment(value: 0xAA000000, label: Text('Oscuro')),
                      ],
                      selected: {app.subtitleBackgroundColor},
                      onSelectionChanged: (values) => app.setSubtitleBackgroundColor(values.first),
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
                    Text('Biblioteca y sesión', style: tt.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Controla cómo XLC M3 Player explora carpetas y restaura tu sesión.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Mostrar la biblioteca multimedia'),
                      subtitle: const Text('Activa la vista de carátulas y colecciones desde el menú Biblioteca.'),
                      value: app.libraryEnabled,
                      onChanged: app.setLibraryEnabled,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Buscar también en subcarpetas'),
                      subtitle: const Text(
                        'Al abrir una carpeta, incluye sus subcarpetas. Puede tardar más en unidades grandes.',
                      ),
                      value: app.recursiveFolderScan,
                      onChanged: app.setRecursiveFolderScan,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Explorar todo el ordenador en Biblioteca'),
                      subtitle: const Text(
                        'Busca automáticamente vídeos y música en las unidades del equipo (omitiendo carpetas del sistema).',
                      ),
                      value: app.scanWholeComputer,
                      onChanged: app.libraryEnabled ? app.setScanWholeComputer : null,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Recordar lista de reproducción'),
                      subtitle: const Text(
                        'Restaura la lista y el elemento seleccionado al volver a abrir la aplicación.',
                      ),
                      value: app.rememberPlaylist,
                      onChanged: app.setRememberPlaylist,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Reanudar desde la última posición'),
                      subtitle: const Text(
                        'Guarda la posición aproximadamente cada cinco segundos. Requiere recordar la lista.',
                      ),
                      value: app.resumePlayback,
                      onChanged: app.rememberPlaylist ? app.setResumePlayback : null,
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
                    Text('General', style: tt.titleMedium),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: app.openDefaultApps,
                          icon: const Icon(Icons.open_in_new_rounded),
                          label: const Text('Reproductor predeterminado'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).maybePop();
                            app.openWelcome();
                          },
                          icon: const Icon(Icons.waving_hand_rounded),
                          label: const Text('Asistente de bienvenida'),
                        ),
                      ],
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
                    Text('Actualizaciones', style: tt.titleMedium),
                    const SizedBox(height: 4),
                    ListenableBuilder(
                      listenable: app.updater,
                      builder: (context, _) => Text(
                        app.updater.currentVersion.isEmpty
                            ? 'XLC M3 Player'
                            : 'XLC M3 Player · versión ${app.updater.currentVersion}',
                        style: tt.bodyMedium
                            ?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: () => showUpdateDialog(context, app),
                      icon: const Icon(Icons.system_update_alt_rounded),
                      label: const Text('Buscar actualizaciones'),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Buscar al iniciar'),
                      subtitle: const Text(
                          'Avisa cuando haya una versión nueva en GitHub.'),
                      value: app.autoUpdate,
                      onChanged: app.setAutoUpdate,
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
                title: const Text('Acerca de XLC M3 Player'),
                subtitle: const Text('Flutter · Material 3 · VLC (libVLC) + MPV (libmpv)'),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'XLC M3 Player',
                  applicationVersion: app.updater.currentVersion,
                  applicationIcon: const XlcLogo(size: 48),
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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Experiencia musical', style: tt.titleMedium),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Fondo dinámico con la carátula'),
                        subtitle: const Text('Desenfoca la portada para crear el fondo de reproducción.'),
                        value: app.musicDynamicBackground,
                        onChanged: app.setMusicDynamicBackground,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Mostrar título, artista y álbum'),
                        value: app.musicShowMetadata,
                        onChanged: app.setMusicShowMetadata,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Transiciones animadas'),
                        value: app.musicAnimations,
                        onChanged: app.setMusicAnimations,
                      ),
                    ],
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


// ───────────────────────── Actualizaciones ─────────────────────────

Future<void> showUpdateDialog(BuildContext context, AppState app,
    {bool check = true}) {
  final st = app.updater.status;
  if (check &&
      st != UpdateStatus.available &&
      st != UpdateStatus.downloading) {
    app.updater.check();
  }
  return showXlcDialog(
    context,
    Builder(
      builder: (context) => xlcDialogShell(
        context,
        'Actualizaciones',
        Icons.system_update_alt_rounded,
        UpdatePanel(app: app),
        width: 520,
        height: 460,
      ),
    ),
  );
}

class UpdatePanel extends StatelessWidget {
  const UpdatePanel({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final u = app.updater;
    return ColoredBox(
      color: cs.surfaceContainerLow,
      child: ListenableBuilder(
        listenable: u,
        builder: (context, _) {
          late final Widget content;
          switch (u.status) {
            case UpdateStatus.idle:
            case UpdateStatus.checking:
              content = Column(
                key: const ValueKey('checking'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  const XlcLogo(size: 72),
                  const SizedBox(height: 20),
                  Text('Buscando actualizaciones…', style: tt.titleMedium),
                  const SizedBox(height: 16),
                  const SizedBox(width: 260, child: M3LinearProgress()),
                ],
              );
            case UpdateStatus.upToDate:
              content = Column(
                key: const ValueKey('ok'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle_rounded, size: 64, color: cs.primary),
                  const SizedBox(height: 16),
                  Text('Estás al día', style: tt.titleLarge),
                  const SizedBox(height: 6),
                  Text('Versión ${u.currentVersion}',
                      style: tt.bodyMedium
                          ?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: u.check,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Buscar de nuevo'),
                  ),
                ],
              );
            case UpdateStatus.available:
              content = Column(
                key: const ValueKey('available'),
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.new_releases_rounded,
                          size: 36, color: cs.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Nueva versión ${u.latestVersion}',
                                style: tt.titleLarge),
                            Text('Tienes la ${u.currentVersion}',
                                style: tt.bodyMedium?.copyWith(
                                    color: cs.onSurfaceVariant)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (u.notes != null && u.notes!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Flexible(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: SingleChildScrollView(
                            child: SelectableText(u.notes!)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: u.downloadAndInstall,
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Descargar e instalar'),
                      ),
                      TextButton(
                        onPressed: u.openReleasePage,
                        child: const Text('Ver en GitHub'),
                      ),
                    ],
                  ),
                ],
              );
            case UpdateStatus.downloading:
              content = Column(
                key: const ValueKey('downloading'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.downloading_rounded, size: 56, color: cs.primary),
                  const SizedBox(height: 16),
                  Text('Descargando ${u.latestVersion}…',
                      style: tt.titleMedium),
                  const SizedBox(height: 16),
                  SizedBox(
                      width: 300,
                      child: M3LinearProgress(value: u.progress)),
                  const SizedBox(height: 8),
                  Text('${(u.progress * 100).round()} %',
                      style: tt.labelLarge
                          ?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 8),
                  Text('La app se cerrará y se reabrirá al terminar.',
                      style: tt.bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant)),
                ],
              );
            case UpdateStatus.error:
              content = Column(
                key: const ValueKey('error'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline_rounded, size: 56, color: cs.error),
                  const SizedBox(height: 16),
                  Text(u.error ?? 'Ocurrió un error',
                      textAlign: TextAlign.center, style: tt.bodyMedium),
                  const SizedBox(height: 20),
                  FilledButton.tonalIcon(
                    onPressed: u.check,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Reintentar'),
                  ),
                ],
              );
          }
          return Padding(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.96, end: 1).animate(a),
                    child: c,
                  ),
                ),
                child: content,
              ),
            ),
          );
        },
      ),
    );
  }
}


/// Selector visual de estilos de la barra de progreso.
class _ProgressStyleCard extends StatelessWidget {
  const _ProgressStyleCard({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Barra de progreso', style: tt.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Ichigo corta el tiempo con su Zangetsu: toca la barra en cualquier punto para saltar allí o arrástrala',
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            for (final st in ProgressStyle.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _StyleTile(
                  style: st,
                  selected: app.progressStyle == st,
                  onTap: () => app.setProgressStyle(st),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StyleTile extends StatelessWidget {
  const _StyleTile(
      {required this.style, required this.selected, required this.onTap});
  final ProgressStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? cs.primary : cs.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                child: Text(
                  style.label,
                  style: tt.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: selected ? cs.primary : cs.onSurface,
                  ),
                ),
              ),
              Expanded(child: ProgressStylePreview(style: style)),
            ],
          ),
        ),
      ),
    );
  }
}
