import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature, ImageFilter;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:expressive_m3/expressive_m3.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:vlc_player/vlc_player.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';
import '../widgets/player_dialogs.dart';
import 'settings_page.dart';

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.app});
  final AppState app;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  bool _overlay = true;
  bool _dropping = false;
  double? _scrub;
  Timer? _hideTimer;
  Timer? _scrubTimer;
  String? _lastPath;
  bool _barHover = false;
  bool? _lastPlaying;

  AppState get app => widget.app;
  bool get _compact => app.compactBars;
  Player get p => app.player;

  /// Estado de buffering idéntico para ambos motores (misma UI, distinta fuente).
  Widget _bufferingBuilder(Widget Function(bool buffering) build) {
    if (app.isVlcEngine) {
      return ValueListenableBuilder<VlcPlayerValue>(
        valueListenable: app.vlcController,
        builder: (_, value, __) => build(vlcValueBuffering(
          value,
          hasMedia: app.hasMedia && !app.switchingEngine,
        )),
      );
    }
    return StreamBuilder<bool>(
      stream: p.stream.buffering,
      initialData: p.state.buffering,
      builder: (_, s) => build(s.data == true),
    );
  }

  @override
  void initState() {
    super.initState();
    app.addListener(_onApp);
    // AppState publica el estado del motor activo sin suscribirse al inactivo.
    _poke();
  }

  @override
  void dispose() {
    app.removeListener(_onApp);
    _hideTimer?.cancel();
    _scrubTimer?.cancel();
    super.dispose();
  }

  void _onApp() {
    if (_lastPlaying != app.playing) {
      _lastPlaying = app.playing;
      if (app.playing) { _poke(); } else {
        _hideTimer?.cancel();
        if (!_overlay && mounted) setState(() => _overlay = true);
      }
    }
    if (app.currentPath != _lastPath) {
      _lastPath = app.currentPath;
      if (mounted) _poke();
    }
  }

  void _poke() {
    if (!_overlay) setState(() => _overlay = true);
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && app.playing && !_barHover && _scrub == null) {
        setState(() => _overlay = false);
      }
    });
  }

  KeyEventResult _handlePlayerKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent) {
      final focused = FocusManager.instance.primaryFocus?.context?.widget;
      if (focused is! EditableText) _poke();
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: _handlePlayerKey,
      child: DropTarget(
      onDragEntered: (_) => setState(() => _dropping = true),
      onDragExited: (_) => setState(() => _dropping = false),
      onDragDone: (d) {
        setState(() => _dropping = false);
        final paths = d.files
            .map((file) => file.path)
            .where((path) => path.isNotEmpty)
            .toList();
        if (paths.isNotEmpty) app.openFiles(paths);
      },
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final cs = Theme.of(context).colorScheme;
          final hasMedia = app.currentPath != null;
          final isAudio = app.isAudio;
          final fs = app.fullscreen;
          final showOverlay = _overlay || !hasMedia;
          // Barra flotante sobre el video (siempre en pantalla completa).
          final floating = fs || app.floatingBar;

          final stage = AnimatedContainer(
            duration: app.reduceMotion ? Duration.zero : const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            color: hasMedia ? Colors.black : cs.surfaceContainerLow,
            child: AnimatedSwitcher(
              duration: app.reduceMotion ? Duration.zero : const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: hasMedia
                  ? (isAudio
                      ? KeyedSubtree(
                          key: ValueKey('music:${app.currentPath}'),
                          child: _musicView(context))
                      : KeyedSubtree(
                          key: const ValueKey('video'), child: _video(context)))
                  : KeyedSubtree(
                      key: const ValueKey('empty'),
                      child: Padding(
                        padding: EdgeInsets.only(
                            bottom: floating ? (_compact ? 100 : 150) : 0),
                        child: _emptyState(context),
                      )),
            ),
          );

          final body = Stack(
            fit: StackFit.expand,
            children: [
              stage,
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !app.isOpening,
                  child: AnimatedSwitcher(
                    duration: app.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.85, end: 1.0).animate(anim),
                        child: child,
                      ),
                    ),
                    child: app.isOpening
                        ? Center(
                            key: const ValueKey('opening'),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.58),
                                shape: BoxShape.circle,
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(16),
                                child: ExpressiveLoadingIndicator(
                                  size: 34,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('not-opening')),
                  ),
                ),
              ),
              if (floating)
                AnimatedPositioned(
                  duration: app.reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  left: fs ? (_compact ? 16 : 24) : (_compact ? 10 : 16),
                  right: fs ? (_compact ? 16 : 24) : (_compact ? 10 : 16),
                  bottom: fs ? (_compact ? 16 : 24) : (_compact ? 10 : 16),
                  child: IgnorePointer(
                    ignoring: !showOverlay,
                    child: AnimatedSlide(
                      offset: showOverlay ? Offset.zero : const Offset(0, 0.3),
                      duration: app.reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      child: AnimatedOpacity(
                        opacity: showOverlay ? 1 : 0,
                        duration: app.reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
                        child: MouseRegion(
                          onEnter: (_) => _barHover = true,
                          onExit: (_) {
                            _barHover = false;
                            _poke();
                          },
                          onHover: (_) => _poke(),
                          child: Center(
                            child: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(maxWidth: 980),
                              child: _controls(context, floating: true),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _dropping ? 1 : 0,
                    duration: app.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    child: AnimatedScale(
                      scale: _dropping ? 1.0 : 0.94,
                      duration: app.reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: ColoredBox(
                        color: cs.primary.withValues(alpha: 0.35),
                        child: const Center(
                          child: Chip(
                            avatar: Icon(Icons.file_download_rounded),
                            label: Text('Suelta para reproducir'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );

          return Column(
            children: [
              Expanded(child: body),
              if (!floating) _controls(context, floating: false),
            ],
          );
        },
      ),
    ),
    );
  }

  // ───────────────────────── Experiencia musical ─────────────────────────

  Widget _musicView(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final metadata = app.musicMetadata;
    final artwork = metadata?.imageMetadata?.data;
    // Algunos archivos pueden contener una portada vacía o dañada. En ese
    // caso usamos el icono musical en vez de dejar fallar el render de imagen.
    final imageProvider =
        artwork == null || artwork.isEmpty ? null : MemoryImage(artwork);
    final path = app.currentPath ?? '';
    final fallbackTitle =
        fileNameOf(path).replaceFirst(RegExp(r'\.[^.]+$'), '');
    final taggedTitle = metadata?.title?.trim();
    final title = taggedTitle != null && taggedTitle.isNotEmpty
        ? taggedTitle
        : fallbackTitle;
    final artist = metadata?.artist?.trim();
    final album = metadata?.album?.trim();
    final side = math.min(
      340.0,
      math.max(190.0, MediaQuery.sizeOf(context).width * 0.34),
    ).toDouble();
    final animationDuration = app.musicAnimations && !app.reduceMotion
        ? const Duration(milliseconds: 420)
        : Duration.zero;

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: animationDuration,
            child: app.musicDynamicBackground && imageProvider != null
                ? ImageFiltered(
                    key: ValueKey('bg:$path:${artwork?.length ?? 0}'),
                    imageFilter: ImageFilter.blur(sigmaX: 34, sigmaY: 34),
                    child: Opacity(
                      opacity: 0.48,
                      child: Image(
                        image: imageProvider,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('bg-empty')),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: app.musicDynamicBackground && imageProvider != null
                    ? [
                        Colors.black.withValues(alpha: 0.58),
                        Colors.black.withValues(alpha: 0.82),
                      ]
                    : [
                        cs.surfaceContainerHigh,
                        cs.surface,
                        app.seed.withValues(alpha: 0.20),
                      ],
              ),
            ),
          ),
        ),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 120),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: app.playing || !app.musicAnimations || app.reduceMotion
                      ? 1.0
                      : 0.94,
                  duration: animationDuration,
                  curve: Curves.easeOutCubic,
                  child: AnimatedSwitcher(
                    duration: animationDuration,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.92, end: 1.0).animate(anim),
                        child: child,
                      ),
                    ),
                    child: SizedBox(
                      key: ValueKey('$path:${artwork?.length ?? 0}'),
                      width: side,
                      height: side,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest,
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black38,
                                blurRadius: 30,
                                offset: Offset(0, 14),
                              ),
                            ],
                          ),
                          child: imageProvider != null
                              ? Image(
                                  image: imageProvider,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Center(
                                    child: Icon(
                                      Icons.music_note_rounded,
                                      size: side * 0.43,
                                      color: app.seed.withValues(alpha: 0.9),
                                    ),
                                  ),
                                )
                              : Center(
                                  child: Icon(
                                    Icons.music_note_rounded,
                                    size: side * 0.43,
                                    color: app.seed.withValues(alpha: 0.9),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                AnimatedSwitcher(
                  duration: animationDuration,
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.12),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey('meta:$path:${app.musicShowMetadata}:$title'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (app.musicShowMetadata) ...[
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 680),
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: tt.headlineSmall?.copyWith(
                                color: imageProvider != null && app.musicDynamicBackground
                                    ? Colors.white
                                    : cs.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            artist != null && artist.isNotEmpty
                                ? artist
                                : 'Artista desconocido',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: tt.titleMedium?.copyWith(
                              color: imageProvider != null && app.musicDynamicBackground
                                  ? Colors.white70
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                          if (album != null && album.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              album,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.bodyMedium?.copyWith(
                                color: imageProvider != null && app.musicDynamicBackground
                                    ? Colors.white60
                                    : cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ] else ...[
                          Icon(Icons.graphic_eq_rounded, size: 36, color: cs.primary),
                          const SizedBox(height: 8),
                          Text('Reproduciendo música', style: tt.titleMedium),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyState(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        child: AnimatedScale(
          scale: _dropping ? 1.03 : 1.0,
          duration: app.reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: app.reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(40),
          decoration: BoxDecoration(
            color: _dropping ? cs.primaryContainer.withValues(alpha: 0.5) : null,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(
              color: _dropping ? cs.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FadeSlideIn(
                from: Offset(0, 20),
                child: PulsingBadge(icon: Icons.movie_creation_rounded),
              ),
              const SizedBox(height: 8),
              FadeSlideIn(
                index: 1,
                from: const Offset(0, 20),
                child: Text('XLC M3 Player', style: tt.headlineMedium),
              ),
              const SizedBox(height: 8),
              FadeSlideIn(
                index: 2,
                from: const Offset(0, 20),
                child: Text(
                  _dropping
                      ? 'Suelta el archivo para reproducirlo'
                      : 'Arrastra videos aquí o ábrelos desde tu equipo',
                  style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: 24),
              FadeSlideIn(
                index: 3,
                from: const Offset(0, 20),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: app.pickAndOpen,
                      icon: const Icon(Icons.video_file_rounded),
                      label: Text(app.strings.openFile),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: app.pickFolderAndOpen,
                      icon: const Icon(Icons.folder_open_rounded),
                      label: Text(app.strings.openFolder),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showSettingsDialog(context, app),
                      icon: const Icon(Icons.tune_rounded),
                      label: Text(app.strings.preferences),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  // ───────────────────────── Video + OSD ─────────────────────────

  Future<void> _showContextMenu(BuildContext context, Offset globalPos) async {
    _poke();
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final position = RelativeRect.fromRect(
      Rect.fromPoints(globalPos, globalPos),
      Offset.zero & overlay.size,
    );
    final action = await showMenu<String>(
      context: context,
      position: position,
      items: [
        PopupMenuItem(
          value: 'play',
          child: ListTile(
            dense: true,
            leading: Icon(app.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
            title: Text(app.playing ? 'Pausar' : 'Reproducir'),
          ),
        ),
        const PopupMenuItem(
          value: 'prev',
          child: ListTile(dense: true, leading: Icon(Icons.skip_previous_rounded), title: Text('Anterior')),
        ),
        const PopupMenuItem(
          value: 'next',
          child: ListTile(dense: true, leading: Icon(Icons.skip_next_rounded), title: Text('Siguiente')),
        ),
        const PopupMenuItem(
          value: 'stop',
          child: ListTile(dense: true, leading: Icon(Icons.stop_rounded), title: Text('Detener')),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'playlist',
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.queue_music_rounded),
            title: Text(app.showPlaylist ? 'Ocultar lista' : 'Mostrar lista'),
          ),
        ),
        PopupMenuItem(
          value: 'fullscreen',
          child: ListTile(
            dense: true,
            leading: Icon(app.fullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded),
            title: Text(app.fullscreen ? 'Salir de pantalla completa' : 'Pantalla completa'),
          ),
        ),
        const PopupMenuItem(
          value: 'fit',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.aspect_ratio_rounded),
            title: Text('Cambiar ajuste de vídeo'),
          ),
        ),
        const PopupMenuItem(
          value: 'rotate',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.rotate_right_rounded),
            title: Text('Rotar 90°'),
          ),
        ),
        PopupMenuItem(
          value: 'pip',
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.picture_in_picture_alt_rounded),
            title: Text(app.pipMode ? 'Salir de Mini-reproductor' : 'Mini-reproductor (PiP)'),
          ),
        ),
        const PopupMenuItem(
          value: 'screenshot',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.camera_alt_rounded),
            title: Text('Capturar fotograma'),
          ),
        ),
        const PopupMenuItem(
          value: 'eq',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.equalizer_rounded),
            title: Text('Ecualizador y sincronización…'),
          ),
        ),
        const PopupMenuItem(
          value: 'sub',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.subtitles_rounded),
            title: Text('Cargar subtítulos…'),
          ),
        ),
        const PopupMenuItem(
          value: 'stats',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.query_stats_rounded),
            title: Text('Estadísticas (Ctrl+I)'),
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'settings',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.tune_rounded),
            title: Text('Preferencias'),
          ),
        ),
      ],
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case 'play':
        app.togglePlay();
      case 'prev':
        app.previous();
      case 'next':
        app.next();
      case 'stop':
        app.stop();
      case 'playlist':
        app.setShowPlaylist(!app.showPlaylist);
      case 'fullscreen':
        app.toggleFullscreen();
      case 'fit':
        final nextFit = switch (app.fit) {
          BoxFit.cover => BoxFit.contain,
          BoxFit.contain => BoxFit.fill,
          _ => BoxFit.cover,
        };
        app.setFit(nextFit);
      case 'rotate':
        app.rotateVideo();
      case 'pip':
        app.togglePipMode();
      case 'screenshot':
        app.takeScreenshot();
      case 'eq':
        showEqualizerDialog(context, app);
      case 'sub':
        app.pickSubtitle();
      case 'stats':
        showStatsDialog(context, app);
      case 'settings':
        showSettingsDialog(context, app);
    }
  }

  Widget _video(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: _overlay ? MouseCursor.defer : SystemMouseCursors.none,
      onHover: (_) => _poke(),
      child: Listener(
        onPointerSignal: (e) {
          if (e is PointerScrollEvent) {
            app.volumeBy(e.scrollDelta.dy < 0 ? 5 : -5);
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: app.togglePlay,
              onDoubleTap: app.toggleFullscreen,
              onSecondaryTapDown: (d) => _showContextMenu(context, d.globalPosition),
              child: app.switchingEngine
                  ? const ColoredBox(color: Colors.black)
                  : Transform.flip(
                      flipX: app.videoFlipH,
                      child: RotatedBox(
                        quarterTurns: app.videoRotation ~/ 90,
                        child: app.isVlcEngine
                            ? VlcPlayer(
                                controller: app.vlcController,
                                backgroundColor: Colors.black,
                                fit: switch (app.fit) {
                                  BoxFit.contain => VlcVideoFit.contain,
                                  BoxFit.fill => VlcVideoFit.fill,
                                  _ => VlcVideoFit.cover,
                                },
                              )
                            : Video(
                                controller: app.controller,
                                controls: NoVideoControls,
                                fit: app.fit,
                                subtitleViewConfiguration: SubtitleViewConfiguration(
                                  style: TextStyle(
                                    fontSize: app.subtitleFontSize,
                                    color: Color(app.subtitleTextColor),
                                    backgroundColor: Color(app.subtitleBackgroundColor),
                                    fontWeight: FontWeight.w600,
                                    shadows: const [Shadow(blurRadius: 3, color: Colors.black)],
                                  ),
                                  textAlign: TextAlign.center,
                                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                                ),
                              ),
                      ),
                    ),
            ),
            // Indicador de carga unificado: barra + círculo iguales en MPV y VLC.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: _bufferingBuilder((buffering) => AnimatedSwitcher(
                    duration: app.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 250),
                    child: buffering
                        ? const M3LinearProgress(
                            key: ValueKey('buf'), height: 10)
                        : const SizedBox(key: ValueKey('nobuf'), height: 10),
                  ),
                ),
              ),
            ),
            Center(
              child: IgnorePointer(
                child: _bufferingBuilder((buffering) => AnimatedScale(
                    scale: buffering ? 1 : 0,
                    duration: app.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 250),
                    curve: Curves.easeOutBack,
                    child: Container(
                      width: 64,
                      height: 64,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh.withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                      ),
                      child: ExpressiveLoadingIndicator(
                        size: 34,
                        color: cs.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Icono grande al pausar / reanudar
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<Osd?>(
                  valueListenable: app.bump,
                  builder: (_, o, __) {
                    if (o == null) return const SizedBox.shrink();
                    return Center(
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(o.id),
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeOut,
                        builder: (_, t, __) {
                          final op = t < 0.2 ? t / 0.2 : 1 - (t - 0.2) / 0.8;
                          return Opacity(
                            opacity: op.clamp(0.0, 1.0).toDouble(),
                            child: Transform.scale(
                              scale: 0.7 + 0.5 * t,
                              child: Container(
                                width: 88,
                                height: 88,
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(o.icon,
                                    size: 48, color: Colors.white),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ),
            // Título
            Positioned(
              top: _compact ? 10 : 16,
              left: _compact ? 10 : 16,
              right: 260,
              child: IgnorePointer(
                child: AnimatedSlide(
                  offset: _overlay ? Offset.zero : const Offset(0, -0.6),
                  duration: app.reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: AnimatedOpacity(
                    opacity: _overlay ? 1 : 0,
                    duration: app.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 250),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        color: cs.surfaceContainerHigh.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: _compact ? 12 : 16,
                              vertical: _compact ? 4 : 8),
                          child: Text(
                            fileNameOf(app.currentPath ?? ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // OSD
            Positioned(
              top: 16,
              right: 16,
              child: IgnorePointer(
                child: ValueListenableBuilder<Osd?>(
                  valueListenable: app.osd,
                  builder: (_, o, __) => AnimatedSwitcher(
                    duration: app.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween<Offset>(
                                begin: const Offset(0.15, 0), end: Offset.zero)
                            .animate(a),
                        child: c,
                      ),
                    ),
                    child: o == null
                        ? const SizedBox.shrink(key: ValueKey('osd-none'))
                        : _osdChip(context, o),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _osdChip(BuildContext context, Osd o) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Material(
      key: const ValueKey('osd'),
      color: cs.surfaceContainerHigh.withValues(alpha: 0.95),
      elevation: 3,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(o.icon, size: 20, color: cs.primary),
                const SizedBox(width: 8),
                Text(o.text, style: tt.labelLarge),
              ],
            ),
            if (o.progress != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: 150,
                  child: M3LinearProgress(
                      value: o.progress, wavy: false, height: 8),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── Controles ─────────────────────────

  Widget _controls(BuildContext context, {required bool floating}) {
    Widget bar = AnimatedSize(
      duration: app.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: app.separateSeek
          ? _controlsSeparated(context, floating: floating)
          : _controlsJoined(context, floating: floating),
    );
    if (_compact) {
      final th = Theme.of(context);
      bar = Theme(
        data: th.copyWith(
          visualDensity: VisualDensity.compact,
          iconButtonTheme: IconButtonThemeData(
            style: IconButton.styleFrom(
              padding: const EdgeInsets.all(5),
              minimumSize: const Size(32, 32),
              iconSize: 20,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
        ),
        child: bar,
      );
    }
    return bar;
  }

  /// Tarjeta translúcida con desenfoque (Material 3) para la barra flotante.
  Widget _glass(BuildContext context, double radius, Widget child) {
    final cs = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.45)),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(color: Color(0x55000000), blurRadius: 24, offset: Offset(0, 8)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Material(
            color: cs.surfaceContainer.withValues(alpha: 0.72),
            shape: shape,
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _controlsSeparated(BuildContext context, {required bool floating}) {
    final cs = Theme.of(context).colorScheme;
    Widget card(Widget child, double radius) {
      final padded = Padding(
        padding: _compact
            ? const EdgeInsets.fromLTRB(14, 2, 14, 2)
            : const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: child,
      );
      if (floating) return _glass(context, radius, padded);
      return Material(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(radius),
        child: padded,
      );
    }
    return Padding(
      padding: floating
          ? EdgeInsets.zero
          : (_compact
              ? const EdgeInsets.fromLTRB(8, 4, 8, 6)
              : const EdgeInsets.fromLTRB(12, 10, 12, 12)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          card(_seekRow(context), 24),
          SizedBox(height: _compact ? 4 : 8),
          card(
            LayoutBuilder(
                builder: (context, c) => _buttons(context, c.maxWidth)),
            28,
          ),
        ],
      ),
    );
  }

  Widget _controlsJoined(BuildContext context, {required bool floating}) {
    final cs = Theme.of(context).colorScheme;
    final content = Padding(
      padding: _compact
          ? EdgeInsets.fromLTRB(14, floating ? 6 : 8, 14, 4)
          : EdgeInsets.fromLTRB(16, floating ? 12 : 14, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _seekRow(context),
          SizedBox(height: _compact ? 0 : 2),
          LayoutBuilder(
              builder: (context, c) => _buttons(context, c.maxWidth)),
        ],
      ),
    );
    if (floating) return _glass(context, 28, content);
    return Material(
      color: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(),
      child: content,
    );
  }

  Widget _seekRow(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: cs.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget row(Duration pos, Duration dur, Duration buffered) {
      final max = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
      final value = (_scrub ?? pos.inMilliseconds.toDouble()).clamp(0.0, max).toDouble();
      return Row(children: [
        SizedBox(width: 64, child: Text(fmtDuration(Duration(milliseconds: value.round())), style: style)),
        Expanded(child: M3Slider(
          key: ValueKey(app.progressStyle), style: app.progressStyle,
          height: _compact ? 28 : 40, wavy: app.progressStyle == ProgressStyle.wave,
          active: app.playing, value: value, max: max,
          buffered: buffered.inMilliseconds.toDouble(),
          onChangeStart: (_) => _scrubTimer?.cancel(),
          onChanged: (v) { setState(() => _scrub = v); _poke(); },
          onChangeEnd: (v) {
            app.seekTo(Duration(milliseconds: v.round()));
            _scrubTimer?.cancel();
            _scrubTimer = Timer(const Duration(milliseconds: 450), () {
              if (mounted) setState(() => _scrub = null);
            });
          },
          labelBuilder: (v) => fmtDuration(Duration(milliseconds: v.round())),
        )),
        SizedBox(width: 64, child: Text(fmtDuration(dur), textAlign: TextAlign.end, style: style)),
      ]);
    }
    if (app.isVlcEngine) {
      return ValueListenableBuilder<VlcPlayerValue>(
        valueListenable: app.vlcController,
        builder: (_, value, __) => row(value.position, value.duration, vlcValueBuffered(value)),
      );
    }
    return StreamBuilder<Duration>(
      stream: p.stream.duration, initialData: p.state.duration,
      builder: (_, ds) => StreamBuilder<Duration>(
        stream: p.stream.position, initialData: p.state.position,
        builder: (_, ps) => StreamBuilder<Duration>(
          stream: p.stream.buffer, initialData: p.state.buffer,
          builder: (_, bs) => row(ps.data ?? Duration.zero, ds.data ?? Duration.zero, bs.data ?? Duration.zero),
        ),
      ),
    );
  }

  List<Widget> _spaced(List<Widget> items, double gap) => [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          items[i],
        ],
      ];

  Widget _buttons(BuildContext context, double w) {
    // 0 = completo, 1 = medio, 2 = compacto
    final tier = w >= 980 ? 0 : (w >= 720 ? 1 : 2);
    final fs = app.fullscreen;

    final transport = <Widget>[
      ListenableBuilder(
        listenable: app,
        builder: (_, __) => MorphPlayButton(
          playing: app.playing,
          size: _compact ? 42 : 56,
          tooltip: app.playing ? 'Pausa (Espacio)' : 'Reproducir (Espacio)',
          onPressed: app.togglePlay,
        ),
      ),
      IconButton(
        tooltip: 'Anterior (P)',
        icon: const Icon(Icons.skip_previous_rounded),
        onPressed: app.previous,
      ),
      IconButton(
        tooltip: 'Detener (S)',
        icon: const Icon(Icons.stop_rounded),
        onPressed: app.stop,
      ),
      IconButton(
        tooltip: 'Siguiente (N)',
        icon: const Icon(Icons.skip_next_rounded),
        onPressed: app.next,
      ),
    ];

    final tools = <Widget>[
      IconButton.filledTonal(
        tooltip:
            fs ? 'Salir de pantalla completa (Esc)' : 'Pantalla completa (F)',
        icon: swapIcon(
            fs ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
            reduceMotion: app.reduceMotion),
        onPressed: app.toggleFullscreen,
      ),
      IconButton.filledTonal(
        tooltip: 'Lista de reproducción (Ctrl+L)',
        isSelected: app.showPlaylist,
        icon: const Icon(Icons.queue_music_outlined),
        selectedIcon: const Icon(Icons.queue_music_rounded),
        onPressed: () => app.setShowPlaylist(!app.showPlaylist),
      ),
      IconButton.outlined(
        tooltip: switch (app.repeat) {
          XlcRepeat.none => 'Repetir: desactivado (L)',
          XlcRepeat.all => 'Repetir: toda la lista (L)',
          XlcRepeat.one => 'Repetir: este elemento (L)',
        },
        isSelected: app.repeat != XlcRepeat.none,
        icon: swapIcon(
            app.repeat == XlcRepeat.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
            reduceMotion: app.reduceMotion),
        selectedIcon: swapIcon(
            app.repeat == XlcRepeat.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
            reduceMotion: app.reduceMotion),
        onPressed: app.cycleRepeat,
      ),
      IconButton.filledTonal(
        tooltip: 'Aleatorio (R)',
        isSelected: app.shuffle,
        icon: const Icon(Icons.shuffle_rounded),
        selectedIcon: const Icon(Icons.shuffle_on_rounded),
        onPressed: app.toggleShuffle,
      ),
      IconButton.filledTonal(
        tooltip: app.pipMode ? 'Salir de Mini-reproductor' : 'Mini-reproductor (PiP)',
        isSelected: app.pipMode,
        icon: const Icon(Icons.picture_in_picture_alt_rounded),
        onPressed: app.togglePipMode,
      ),
    ];

    return Padding(
      padding: EdgeInsets.only(top: _compact ? 0 : 4),
      child: Row(
        children: [
          // Transporte: el botón principal respira un poco más que el resto.
          transport.first,
          const SizedBox(width: 14),
          ..._spaced(transport.sublist(1), 8),
          if (tier <= 1) ...[
            const SizedBox(width: 24),
            ..._spaced(tools, 8),
          ],
          const Spacer(),
          if (tier == 2) ...[
            // Modo compacto: las herramientas se agrupan en un solo menú.
            _moreMenu(),
            const SizedBox(width: 12),
          ] else ...[
            ..._spaced([
              _speedMenu(compact: tier == 1),
              if (tier == 0) _tracksMenu(subtitle: true),
              if (tier == 0) _tracksMenu(subtitle: false),
            ], 8),
            const SizedBox(width: 16),
          ],
          _volume(tier),
        ],
      ),
    );
  }

  /// Menú "más opciones" (solo en modo compacto).
  Widget _moreMenu() {
    return ListenableBuilder(
      listenable: app,
      builder: (_, __) {
        final fs = app.fullscreen;
        final rate = app.currentRate;
        final audio = app.audioEntries();
        final subs = app.subtitleEntries();
        Widget check(bool v) => v
            ? const Icon(Icons.check_rounded, size: 18)
            : const SizedBox(width: 18);
        MenuItemButton entry(TrackEntry e) => MenuItemButton(
              leadingIcon: check(e.selected),
              onPressed: e.onTap,
              child: Text(e.label),
            );
        return MenuAnchor(
          menuChildren: [
            MenuItemButton(
              leadingIcon: Icon(
                  fs ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                  size: 18),
              onPressed: app.toggleFullscreen,
              child: Text(fs ? 'Salir de pantalla completa' : 'Pantalla completa'),
            ),
            MenuItemButton(
              leadingIcon: check(app.showPlaylist),
              onPressed: () => app.setShowPlaylist(!app.showPlaylist),
              child: const Text('Lista de reproducción'),
            ),
            MenuItemButton(
              leadingIcon: Icon(
                  app.repeat == XlcRepeat.one
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  size: 18),
              onPressed: app.cycleRepeat,
              child: Text(switch (app.repeat) {
                XlcRepeat.none => 'Repetir: desactivado',
                XlcRepeat.all => 'Repetir: toda la lista',
                XlcRepeat.one => 'Repetir: este elemento',
              }),
            ),
            MenuItemButton(
              leadingIcon: check(app.shuffle),
              onPressed: app.toggleShuffle,
              child: const Text('Aleatorio'),
            ),
            const Divider(height: 8, indent: 12, endIndent: 12),
            SubmenuButton(
              leadingIcon: const Icon(Icons.speed_rounded, size: 18),
              menuChildren: [
                for (final r in kSpeeds)
                  MenuItemButton(
                    leadingIcon: check((r - rate).abs() < 0.001),
                    onPressed: () => app.setRate(r),
                    child: Text(speedLabel(r)),
                  ),
              ],
              child: Text('Velocidad (${speedLabel(rate)})'),
            ),
            SubmenuButton(
              leadingIcon: const Icon(Icons.closed_caption_rounded, size: 18),
              menuChildren: [
                MenuItemButton(
                  leadingIcon: const Icon(Icons.subtitles_rounded, size: 18),
                  onPressed: app.pickSubtitle,
                  child: const Text('Agregar archivo…'),
                ),
                if (subs.isEmpty)
                  const MenuItemButton(child: Text('Sin pistas disponibles'))
                else
                  for (final e in subs) entry(e),
              ],
              child: const Text('Subtítulos'),
            ),
            SubmenuButton(
              leadingIcon: const Icon(Icons.audiotrack_rounded, size: 18),
              menuChildren: [
                if (audio.isEmpty)
                  const MenuItemButton(child: Text('Sin pistas disponibles'))
                else
                  for (final e in audio) entry(e),
              ],
              child: const Text('Pista de audio'),
            ),
          ],
          builder: (context, controller, _) => IconButton.filledTonal(
            tooltip: 'Más opciones',
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () =>
                controller.isOpen ? controller.close() : controller.open(),
          ),
        );
      },
    );
  }

  Widget _volume(int tier) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: app,
      builder: (_, __) {
        final v = app.volume.clamp(0.0, 200.0).toDouble();
        return Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(tooltip: 'Silenciar (M)', icon: swapIcon(volumeIcon(v), reduceMotion: app.reduceMotion), onPressed: app.toggleMute),
          const SizedBox(width: 4),
          SizedBox(width: tier == 0 ? 130 : (tier == 1 ? 90 : 80),
            child: M3Slider(value: v, max: 200, height: _compact ? 24 : 32,
              onChanged: (x) { app.setVolume(x); _poke(); },
              labelBuilder: (x) => '${x.round()} %')),
          if (tier == 0) SizedBox(width: 48, child: Text('${v.round()} %',
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: cs.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()]))),
        ]);
      },
    );
  }

  Widget _speedMenu({required bool compact}) {
    return ListenableBuilder(
      listenable: app,
      builder: (_, __) {
        final rate = app.currentRate;
        return MenuAnchor(
          menuChildren: [
            for (final r in kSpeeds)
              MenuItemButton(
                leadingIcon: (r - rate).abs() < 0.001
                    ? const Icon(Icons.check_rounded, size: 18)
                    : const SizedBox(width: 18),
                onPressed: () => app.setRate(r),
                child: Text(speedLabel(r)),
              ),
          ],
          builder: (context, controller, _) {
            void toggle() => controller.isOpen ? controller.close() : controller.open();
            if (compact) return IconButton.filledTonal(
              tooltip: 'Velocidad (${speedLabel(rate)})',
              icon: const Icon(Icons.speed_rounded), onPressed: toggle);
            return FilledButton.tonalIcon(
              icon: const Icon(Icons.speed_rounded),
              label: Text(speedLabel(rate)), onPressed: toggle);
          },
        );
      },
    );
  }

  Widget _tracksMenu({required bool subtitle}) {
    return ListenableBuilder(
      listenable: app,
      builder: (_, __) {
        final entries =
            subtitle ? app.subtitleEntries() : app.audioEntries();
        return MenuAnchor(
          menuChildren: [
            if (subtitle)
              MenuItemButton(
                leadingIcon: const Icon(Icons.subtitles_rounded, size: 18),
                onPressed: app.pickSubtitle,
                child: const Text('Agregar archivo…'),
              ),
            if (entries.isEmpty)
              const MenuItemButton(child: Text('Sin pistas disponibles'))
            else
              for (final e in entries)
                MenuItemButton(
                  leadingIcon: e.selected
                      ? const Icon(Icons.check_rounded, size: 18)
                      : const SizedBox(width: 18),
                  onPressed: e.onTap,
                  child: Text(e.label),
                ),
          ],
          builder: (context, controller, _) => IconButton(
            tooltip: subtitle ? 'Subtítulos' : 'Pista de audio',
            icon: Icon(subtitle
                ? Icons.closed_caption_rounded
                : Icons.audiotrack_rounded),
            onPressed: () =>
                controller.isOpen ? controller.close() : controller.open(),
          ),
        );
      },
    );
  }
}
