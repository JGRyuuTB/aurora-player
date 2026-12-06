import 'package:flutter/material.dart';
import 'package:window_manager/legacy.dart';

import '../app_state.dart';
import '../pages/settings_page.dart';
import '../pages/library_page.dart';
import 'm3_widgets.dart';
import 'player_dialogs.dart';

/// Barra de menús al estilo VLC, con componentes Material 3.
class XlcMenuBar extends StatelessWidget {
  const XlcMenuBar({super.key, required this.app});
  final AppState app;

  Widget _item(
    BuildContext context, {
    required String label,
    IconData? icon,
    String? shortcut,
    VoidCallback? onPressed,
    bool checked = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    return MenuItemButton(
      onPressed: onPressed,
      leadingIcon: checked
          ? Icon(Icons.check_rounded, size: 20, color: cs.primary)
          : (icon != null ? Icon(icon, size: 20) : const SizedBox(width: 20)),
      trailingIcon: shortcut == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 24),
              child: Text(shortcut,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: cs.onSurfaceVariant)),
            ),
      child: Text(label),
    );
  }

  Widget _sub(BuildContext context, String label, List<Widget> children,
      {IconData? icon}) {
    return SubmenuButton(
      leadingIcon: icon != null
          ? Icon(icon, size: 20)
          : const SizedBox(width: 20),
      menuChildren: children,
      child: Text(label),
    );
  }

  static const _div = Divider(height: 8, indent: 12, endIndent: 12);

  List<Widget> _trackItems(BuildContext context, List<TrackEntry> entries) {
    if (entries.isEmpty) {
      return [_item(context, label: 'Sin pistas disponibles')];
    }
    return [
      for (final e in entries)
        _item(context, label: e.label, checked: e.selected, onPressed: e.onTap),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!app.compactBars) return _build(context);
    final th = Theme.of(context);
    return Theme(
      data: th.copyWith(
        menuBarTheme: MenuBarThemeData(
          style: th.menuBarTheme.style?.copyWith(
            minimumSize: const WidgetStatePropertyAll(Size(0, 30)),
            maximumSize: const WidgetStatePropertyAll(Size(double.infinity, 30)),
            padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 4)),
          ),
        ),
        menuButtonTheme: MenuButtonThemeData(
          style: th.menuButtonTheme.style?.copyWith(
            visualDensity: VisualDensity.compact,
            minimumSize: const WidgetStatePropertyAll(Size(0, 30)),
            padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 10)),
          ),
        ),
      ),
      child: Builder(builder: _build),
    );
  }

  Widget _build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Material(
      color: cs.surfaceContainer,
      child: Row(
        children: [
          MenuBar(
            children: [
              // ───────── Medio ─────────
              SubmenuButton(
                menuChildren: [
                  _item(context,
                      label: 'Abrir archivo(s)…',
                      icon: Icons.video_file_rounded,
                      shortcut: 'Ctrl+O',
                      onPressed: app.pickAndOpen),
                  _item(context,
                      label: 'Abrir carpeta…',
                      icon: Icons.folder_open_rounded,
                      shortcut: 'Ctrl+F',
                      onPressed: app.pickFolderAndOpen),
                  _item(context,
                      label: 'Abrir ubicación de red…',
                      icon: Icons.link_rounded,
                      shortcut: 'Ctrl+U',
                      onPressed: () => showOpenUrlDialog(context, app)),
                  _div,
                  _item(context,
                      label: 'Importar lista (.m3u/.m3u8)…',
                      icon: Icons.playlist_play_rounded,
                      onPressed: app.importM3u),
                  _item(context,
                      label: 'Exportar lista (.m3u8)…',
                      icon: Icons.save_alt_rounded,
                      onPressed: app.playlist.isEmpty ? null : app.exportM3u),
                  _div,
                  _item(context,
                      label: 'Agregar archivo(s) a la lista…',
                      icon: Icons.playlist_add_rounded,
                      shortcut: 'Ctrl+Mayús+O',
                      onPressed: app.pickAndAdd),
                  _item(context,
                      label: 'Agregar carpeta a la lista…',
                      icon: Icons.create_new_folder_rounded,
                      onPressed: app.pickFolderAndAdd),
                  _div,
                  _sub(
                    context,
                    'Abrir reciente',
                    [
                      if (app.recents.isEmpty)
                        _item(context, label: 'Sin elementos')
                      else ...[
                        for (final r in app.recents.take(10))
                          _item(context,
                              label: fileNameOf(r),
                              onPressed: () => app.openFile(r)),
                        _div,
                        _item(context,
                            label: 'Borrar historial',
                            icon: Icons.delete_sweep_rounded,
                            onPressed: () {
                              app.clearRecents();
                              app.toast('Historial borrado');
                            }),
                      ],
                    ],
                    icon: Icons.history_rounded,
                  ),
                  _div,
                  _item(context,
                      label: 'Salir',
                      icon: Icons.logout_rounded,
                      shortcut: 'Ctrl+Q',
                      onPressed: () => windowManager.close()),
                ],
                child: const Text('Medio'),
              ),

              // ───────── Biblioteca ─────────
              SubmenuButton(
                menuChildren: [
                  _item(
                    context,
                    label: app.libraryEnabled ? 'Abrir biblioteca multimedia' : 'Biblioteca desactivada en Ajustes',
                    icon: Icons.video_library_rounded,
                    onPressed: app.libraryEnabled
                        ? () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => LibraryPage(app: app),
                              ),
                            )
                        : null,
                  ),
                ],
                child: const Text('Biblioteca'),
              ),

              // ───────── Reproducción ─────────
              SubmenuButton(
                menuChildren: [
                  _item(context,
                      label: app.playing ? 'Pausa' : 'Reproducir',
                      icon: app.playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      shortcut: 'Espacio',
                      onPressed: app.togglePlay),
                  _item(context,
                      label: 'Detener',
                      icon: Icons.stop_rounded,
                      shortcut: 'S',
                      onPressed: app.stop),
                  _item(context,
                      label: 'Anterior',
                      icon: Icons.skip_previous_rounded,
                      shortcut: 'P',
                      onPressed: app.previous),
                  _item(context,
                      label: 'Siguiente',
                      icon: Icons.skip_next_rounded,
                      shortcut: 'N',
                      onPressed: app.next),
                  _div,
                  _sub(
                    context,
                    'Velocidad',
                    [
                      for (final r in kSpeeds)
                        _item(context,
                            label: r == 1.0 ? 'Normal (1x)' : speedLabel(r),
                            checked: (app.currentRate - r).abs() < 0.001,
                            onPressed: () => app.setRate(r)),
                      _div,
                      _item(context,
                          label: 'Más lenta',
                          shortcut: '[',
                          onPressed: () => app.rateStep(-1)),
                      _item(context,
                          label: 'Más rápida',
                          shortcut: ']',
                          onPressed: () => app.rateStep(1)),
                    ],
                    icon: Icons.speed_rounded,
                  ),
                  _sub(
                    context,
                    'Saltar',
                    [
                      _item(context,
                          label: 'Atrás 10 segundos',
                          icon: Icons.replay_10_rounded,
                          onPressed: () => app.seekBy(-10)),
                      _item(context,
                          label: 'Adelante 10 segundos',
                          icon: Icons.forward_10_rounded,
                          onPressed: () => app.seekBy(10)),
                      _item(context,
                          label: 'Atrás 1 minuto',
                          shortcut: 'Ctrl+←',
                          onPressed: () => app.seekBy(-60)),
                      _item(context,
                          label: 'Adelante 1 minuto',
                          shortcut: 'Ctrl+→',
                          onPressed: () => app.seekBy(60)),
                      _item(context,
                          label: 'Atrás 5 minutos',
                          onPressed: () => app.seekBy(-300)),
                      _item(context,
                          label: 'Adelante 5 minutos',
                          onPressed: () => app.seekBy(300)),
                    ],
                    icon: Icons.fast_forward_rounded,
                  ),
                  _div,
                  _item(context,
                      label: switch (app.repeat) {
                        XlcRepeat.none => 'Repetir: desactivado',
                        XlcRepeat.all => 'Repetir: toda la lista',
                        XlcRepeat.one => 'Repetir: este elemento',
                      },
                      icon: app.repeat == XlcRepeat.one
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded,
                      shortcut: 'L',
                      onPressed: app.cycleRepeat),
                  _item(context,
                      label: 'Aleatorio',
                      icon: Icons.shuffle_rounded,
                      checked: app.shuffle,
                      shortcut: 'R',
                      onPressed: app.toggleShuffle),
                  _div,
                  _sub(
                    context,
                    'Bucle A-B',
                    [
                      _item(context,
                          label: 'Fijar punto A',
                          checked: app.loopA != null,
                          onPressed: app.setLoopA),
                      _item(context,
                          label: 'Fijar punto B',
                          checked: app.loopB != null,
                          onPressed: app.setLoopB),
                      _item(context,
                          label: 'Desactivar bucle A-B',
                          onPressed: app.clearLoopAB),
                    ],
                    icon: Icons.repeat_on_rounded,
                  ),
                  _item(context,
                      label: 'Temporizador de apagado…',
                      icon: Icons.bedtime_rounded,
                      checked: app.sleepRemaining != null || app.sleepAfterCurrent,
                      onPressed: () => showSleepTimerDialog(context, app)),
                ],
                child: const Text('Reproducción'),
              ),

              // ───────── Audio ─────────
              SubmenuButton(
                menuChildren: [
                  _sub(context, 'Pista de audio',
                      _trackItems(context, app.audioEntries()),
                      icon: Icons.audiotrack_rounded),
                  _div,
                  _item(context,
                      label: 'Subir volumen',
                      icon: Icons.volume_up_rounded,
                      shortcut: '↑',
                      onPressed: () => app.volumeBy(5)),
                  _item(context,
                      label: 'Bajar volumen',
                      icon: Icons.volume_down_rounded,
                      shortcut: '↓',
                      onPressed: () => app.volumeBy(-5)),
                  _item(context,
                      label: 'Silenciar',
                      icon: Icons.volume_off_rounded,
                      shortcut: 'M',
                      onPressed: app.toggleMute),
                  _div,
                  _item(context,
                      label: 'Ecualizador y sincronización…',
                      icon: Icons.equalizer_rounded,
                      onPressed: () => showEqualizerDialog(context, app)),
                ],
                child: const Text('Audio'),
              ),

              // ───────── Video ─────────
              SubmenuButton(
                menuChildren: [
                  _item(context,
                      label: app.fullscreen
                          ? 'Salir de pantalla completa'
                          : 'Pantalla completa',
                      icon: app.fullscreen
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                      shortcut: 'F',
                      onPressed: app.toggleFullscreen),
                  _sub(
                    context,
                    'Ajuste del video',
                    [
                      _item(context,
                          label: 'Ajustar a la ventana',
                          checked: app.fit == BoxFit.contain,
                          onPressed: () => app.setFit(BoxFit.contain)),
                      _item(context,
                          label: 'Rellenar (recortar)',
                          checked: app.fit == BoxFit.cover,
                          onPressed: () => app.setFit(BoxFit.cover)),
                      _item(context,
                          label: 'Estirar',
                          checked: app.fit == BoxFit.fill,
                          onPressed: () => app.setFit(BoxFit.fill)),
                    ],
                    icon: Icons.aspect_ratio_rounded,
                  ),
                  _item(context,
                      label: 'Siempre visible',
                      icon: Icons.push_pin_rounded,
                      checked: app.alwaysOnTop,
                      onPressed: app.toggleAlwaysOnTop),
                  _item(context,
                      label: 'Mini-reproductor (PiP)',
                      icon: Icons.picture_in_picture_alt_rounded,
                      checked: app.pipMode,
                      onPressed: app.togglePipMode),
                  _div,
                  _item(context,
                      label: 'Rotar 90°',
                      icon: Icons.rotate_right_rounded,
                      onPressed: app.rotateVideo),
                  _item(context,
                      label: 'Voltear horizontalmente',
                      icon: Icons.flip_rounded,
                      checked: app.videoFlipH,
                      onPressed: app.toggleFlipVideo),
                  _item(context,
                      label: 'Capturar fotograma',
                      icon: Icons.camera_alt_rounded,
                      onPressed: app.takeScreenshot),
                ],
                child: const Text('Video'),
              ),

              // ───────── Subtítulos ─────────
              SubmenuButton(
                menuChildren: [
                  _item(context,
                      label: 'Agregar archivo de subtítulos…',
                      icon: Icons.subtitles_rounded,
                      onPressed: app.pickSubtitle),
                  _sub(context, 'Pista de subtítulos',
                      _trackItems(context, app.subtitleEntries()),
                      icon: Icons.closed_caption_rounded),
                ],
                child: const Text('Subtítulos'),
              ),

              // ───────── Herramientas ─────────
              SubmenuButton(
                menuChildren: [
                  _item(context,
                      label: 'Preferencias',
                      icon: Icons.tune_rounded,
                      shortcut: 'Ctrl+P',
                      onPressed: () => showSettingsDialog(context, app)),
                  _item(context,
                      label: 'Estadísticas de reproducción',
                      icon: Icons.query_stats_rounded,
                      shortcut: 'Ctrl+I',
                      onPressed: () => showStatsDialog(context, app)),
                ],
                child: const Text('Herramientas'),
              ),

              // ───────── Vista ─────────
              SubmenuButton(
                menuChildren: [
                  _item(context,
                      label: 'Lista de reproducción',
                      icon: Icons.queue_music_rounded,
                      checked: app.showPlaylist,
                      shortcut: 'Ctrl+L',
                      onPressed: () => app.setShowPlaylist(!app.showPlaylist)),
                  _item(context,
                      label: 'Barra flotante sobre el video',
                      icon: Icons.picture_in_picture_alt_rounded,
                      checked: app.floatingBar,
                      onPressed: () => app.setFloatingBar(!app.floatingBar)),
                  _item(context,
                      label: 'Barras compactas',
                      icon: Icons.density_small_rounded,
                      checked: app.compactBars,
                      onPressed: () => app.setCompactBars(!app.compactBars)),
                  _item(context,
                      label: 'Barra de progreso separada',
                      icon: Icons.splitscreen_rounded,
                      checked: app.separateSeek,
                      onPressed: () => app.setSeparateSeek(!app.separateSeek)),
                  _item(context,
                      label: 'Interfaz mínima',
                      icon: Icons.view_compact_rounded,
                      checked: app.minimal,
                      shortcut: 'Ctrl+H',
                      onPressed: app.toggleMinimal),
                ],
                child: const Text('Vista'),
              ),

              // ───────── Ayuda ─────────
              SubmenuButton(
                menuChildren: [
                  _item(context,
                      label: 'Atajos de teclado',
                      icon: Icons.keyboard_rounded,
                      onPressed: () => showShortcutsDialog(context)),
                  _item(context,
                      label: 'Asistente de bienvenida',
                      icon: Icons.waving_hand_rounded,
                      onPressed: app.openWelcome),
                  _item(context,
                      label: 'Buscar actualizaciones…',
                      icon: Icons.system_update_alt_rounded,
                      onPressed: () => showUpdateDialog(context, app)),
                  _item(context,
                      label: 'Acerca de XLC M3 Player',
                      icon: Icons.info_outline_rounded,
                      onPressed: () => showAboutDialog(
                            context: context,
                            applicationName: 'XLC M3 Player',
                            applicationVersion: app.updater.currentVersion,
                            applicationIcon: const XlcLogo(size: 48),
                          )),
                ],
                child: const Text('Ayuda'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
