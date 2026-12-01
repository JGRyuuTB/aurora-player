import 'dart:async';
import 'dart:ui' show FontFeature, ImageFilter;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:vlc_player/vlc_player.dart';

import '../app_state.dart';
import '../widgets/m3_widgets.dart';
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
  StreamSubscription<bool>? _playSub;

  AppState get app => widget.app;
  bool get _compact => app.compactBars;
  Player get p => app.player;

  @override
  void initState() {
    super.initState();
    app.addListener(_onApp);
    // Pausado: la barra y el cursor se quedan visibles; reproduciendo: se
    // ocultan tras unos segundos sin actividad.
    _playSub = p.stream.playing.listen((playing) {
      if (!mounted) return;
      if (playing) {
        _poke();
      } else {
        _hideTimer?.cancel();
        if (!_overlay) setState(() => _overlay = true);
      }
    });
    _poke();
  }

  @override
  void dispose() {
    app.removeListener(_onApp);
    _playSub?.cancel();
    _hideTimer?.cancel();
    _scrubTimer?.cancel();
    super.dispose();
  }

  void _onApp() {
    if (app.currentPath != _lastPath) {
      _lastPath = app.currentPath;
      if (mounted) _poke();
    }
  }

  void _poke() {
    if (!_overlay) setState(() => _overlay = true);
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && p.state.playing && !_barHover && _scrub == null) {
        setState(() => _overlay = false);
      }
    });
  }

  KeyEventResult _handlePlayerKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final focused = FocusManager.instance.primaryFocus?.context?.widget;
    if (focused is EditableText) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final control = HardwareKeyboard.instance.isControlPressed;
    if (control && key == LogicalKeyboardKey.keyL) {
      app.setShowPlaylist(!app.showPlaylist);
    } else if (key == LogicalKeyboardKey.space) {
      app.togglePlay();
    } else if (key == LogicalKeyboardKey.arrowRight) {
      app.seekBy(HardwareKeyboard.instance.isShiftPressed ? 60 : 5);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      app.seekBy(HardwareKeyboard.instance.isShiftPressed ? -60 : -5);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      app.volumeBy(5);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      app.volumeBy(-5);
    } else if (key == LogicalKeyboardKey.keyF) {
      app.toggleFullscreen();
    } else if (key == LogicalKeyboardKey.escape && app.fullscreen) {
      app.setFullscreen(false);
    } else if (key == LogicalKeyboardKey.keyM) {
      app.toggleMute();
    } else if (key == LogicalKeyboardKey.keyN) {
      app.next();
    } else if (key == LogicalKeyboardKey.keyP) {
      app.previous();
    } else if (key == LogicalKeyboardKey.keyS) {
      app.stop();
    } else if (key == LogicalKeyboardKey.keyR) {
      app.toggleShuffle();
    } else if (key == LogicalKeyboardKey.keyL) {
      app.cycleRepeat();
    } else {
      return KeyEventResult.ignored;
    }
    _poke();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (app.isVlcEngine) {
      return Focus(autofocus: true, onKeyEvent: _handlePlayerKey,
          child: _VlcPlaybackSurface(app: app));
    }
    return Focus(
      autofocus: true,
      onKeyEvent: _handlePlayerKey,
      child: DropTarget(
      onDragEntered: (_) => setState(() => _dropping = true),
      onDragExited: (_) => setState(() => _dropping = false),
      onDragDone: (d) {
        setState(() => _dropping = false);
        final paths = d.files.map((f) => f.path).toList();
        if (paths.isNotEmpty) app.openFiles(paths);
      },
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final cs = Theme.of(context).colorScheme;
          final hasVideo = app.currentPath != null;
          final fs = app.fullscreen;
          final showOverlay = _overlay || !hasVideo;
          // Barra flotante sobre el video (siempre en pantalla completa).
          final floating = fs || app.floatingBar;

          final stage = AnimatedContainer(
            duration: (fs || app.reduceMotion || app.fullscreenTransition) ? Duration.zero : const Duration(milliseconds: 180),
            color: hasVideo ? Colors.black : cs.surfaceContainerLow,
            child: AnimatedSwitcher(
              duration: (app.reduceMotion || app.fullscreenTransition) ? Duration.zero : const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: hasVideo
                  ? KeyedSubtree(
                      key: const ValueKey('video'), child: _video(context))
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
              if (app.isOpening)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.58),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 22, vertical: 16),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Text(
                                'Abriendo archivo…',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (floating)
                Positioned(
                  left: fs ? (_compact ? 16 : 24) : (_compact ? 10 : 16),
                  right: fs ? (_compact ? 16 : 24) : (_compact ? 10 : 16),
                  bottom: fs ? (_compact ? 16 : 24) : (_compact ? 10 : 16),
                  child: IgnorePointer(
                    ignoring: !showOverlay,
                    child: AnimatedSlide(
                      offset: showOverlay ? Offset.zero : const Offset(0, 0.3),
                      duration: (app.reduceMotion || app.fullscreenTransition) ? Duration.zero : const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      child: AnimatedOpacity(
                        opacity: showOverlay ? 1 : 0,
                        duration: (app.reduceMotion || app.fullscreenTransition) ? Duration.zero : const Duration(milliseconds: 250),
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
                    duration: const Duration(milliseconds: 200),
                    child: ColoredBox(
                      color: cs.primary.withValues(alpha: 0.35),
                      child: Center(
                        child: Chip(
                          avatar: const Icon(Icons.file_download_rounded),
                          label: const Text('Suelta para reproducir'),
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

  // ───────────────────────── Estado vacío ─────────────────────────

  Widget _emptyState(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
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
                      label: const Text('Abrir archivo'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: app.pickFolderAndOpen,
                      icon: const Icon(Icons.folder_open_rounded),
                      label: const Text('Abrir carpeta'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showSettingsDialog(context, app),
                      icon: const Icon(Icons.tune_rounded),
                      label: const Text('Preferencias'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────────── Video + OSD ─────────────────────────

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
              child: Video(
                controller: app.controller,
                controls: NoVideoControls,
                fit: app.fit,
                subtitleViewConfiguration: SubtitleViewConfiguration(
                  style: TextStyle(
                    fontSize: app.subtitleFontSize,
                    color: Color(app.subtitleTextColor),
                    backgroundColor: Color(app.subtitleBackgroundColor),
                    fontWeight: FontWeight.w600,
                    shadows: const [
                      Shadow(blurRadius: 3, color: Colors.black),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                ),
              ),
            ),
            // Progreso lineal ondulado mientras carga
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: StreamBuilder<bool>(
                  stream: p.stream.buffering,
                  initialData: p.state.buffering,
                  builder: (_, s) => AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: s.data == true
                        ? const M3LinearProgress(
                            key: ValueKey('buf'), height: 10)
                        : const SizedBox(key: ValueKey('nobuf'), height: 10),
                  ),
                ),
              ),
            ),
            // Indicador circular central
            Center(
              child: IgnorePointer(
                child: StreamBuilder<bool>(
                  stream: p.stream.buffering,
                  initialData: p.state.buffering,
                  builder: (_, s) => AnimatedScale(
                    scale: s.data == true ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutBack,
                    child: Container(
                      width: 64,
                      height: 64,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh.withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                      ),
                      child: const CircularProgressIndicator(),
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
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: AnimatedOpacity(
                    opacity: _overlay ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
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
                    duration: const Duration(milliseconds: 220),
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
      duration: const Duration(milliseconds: 260),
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
    return StreamBuilder<Duration>(
      stream: p.stream.duration,
      initialData: p.state.duration,
      builder: (_, ds) {
        final dur = ds.data ?? Duration.zero;
        final max = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
        return StreamBuilder<Duration>(
          stream: p.stream.position,
          initialData: p.state.position,
          builder: (_, ps) {
            final pos = ps.data ?? Duration.zero;
            return StreamBuilder<Duration>(
              stream: p.stream.buffer,
              initialData: p.state.buffer,
              builder: (_, bs) {
                final buf = (bs.data ?? Duration.zero).inMilliseconds.toDouble();
                final value = (_scrub ?? pos.inMilliseconds.toDouble())
                    .clamp(0.0, max)
                    .toDouble();
                return Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Text(
                          fmtDuration(Duration(milliseconds: value.round())),
                          style: style),
                    ),
                    Expanded(
                      child: M3Slider(
                        key: ValueKey(app.progressStyle),
                        style: app.progressStyle,
                        height: _compact ? 28 : 40,
                        wavy: app.progressStyle == ProgressStyle.wave,
                        active: app.playing,
                        value: value,
                        max: max,
                        buffered: buf,
                        onChangeStart: (_) => _scrubTimer?.cancel(),
                        onChanged: (v) {
                          setState(() => _scrub = v);
                          _poke();
                        },
                        onChangeEnd: (v) {
                          p.seek(Duration(milliseconds: v.round()));
                          _scrubTimer?.cancel();
                          _scrubTimer = Timer(
                            const Duration(milliseconds: 450),
                            () {
                              if (mounted) setState(() => _scrub = null);
                            },
                          );
                        },
                        labelBuilder: (v) =>
                            fmtDuration(Duration(milliseconds: v.round())),
                      ),
                    ),
                    SizedBox(
                      width: 64,
                      child: Text(fmtDuration(dur),
                          textAlign: TextAlign.end, style: style),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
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
      StreamBuilder<bool>(
        stream: p.stream.playing,
        initialData: p.state.playing,
        builder: (_, s) {
          final playing = s.data ?? false;
          return MorphPlayButton(
            playing: playing,
            size: _compact ? 42 : 56,
            tooltip: playing ? 'Pausa (Espacio)' : 'Reproducir (Espacio)',
            onPressed: app.togglePlay,
          );
        },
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
            fs ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded),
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
        icon: swapIcon(app.repeat == XlcRepeat.one
            ? Icons.repeat_one_rounded
            : Icons.repeat_rounded),
        selectedIcon: swapIcon(app.repeat == XlcRepeat.one
            ? Icons.repeat_one_rounded
            : Icons.repeat_rounded),
        onPressed: app.cycleRepeat,
      ),
      IconButton.filledTonal(
        tooltip: 'Aleatorio (R)',
        isSelected: app.shuffle,
        icon: const Icon(Icons.shuffle_rounded),
        selectedIcon: const Icon(Icons.shuffle_on_rounded),
        onPressed: app.toggleShuffle,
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
    return StreamBuilder<Track>(
      stream: p.stream.track,
      initialData: p.state.track,
      builder: (_, __) {
        final fs = app.fullscreen;
        final rate = p.state.rate;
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
    return StreamBuilder<double>(
      stream: p.stream.volume,
      initialData: p.state.volume,
      builder: (_, s) {
        final v = (s.data ?? 100.0).clamp(0.0, 100.0).toDouble();
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Silenciar (M)',
              icon: swapIcon(volumeIcon(v)),
              onPressed: app.toggleMute,
            ),
            const SizedBox(width: 4),
            SizedBox(
              width: tier == 0 ? 130 : (tier == 1 ? 90 : 80),
              child: M3Slider(
                value: v,
                max: 100,
                height: _compact ? 24 : 32,
                onChanged: (x) {
                  app.setVolume(x);
                  _poke();
                },
                labelBuilder: (x) => '${x.round()} %',
              ),
            ),
            if (tier == 0)
              SizedBox(
                width: 48,
                child: Text(
                  '${v.round()} %',
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: cs.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _speedMenu({required bool compact}) {
    return StreamBuilder<double>(
      stream: p.stream.rate,
      initialData: p.state.rate,
      builder: (_, s) {
        final rate = s.data ?? 1.0;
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
            void toggle() =>
                controller.isOpen ? controller.close() : controller.open();
            if (compact) {
              return IconButton.filledTonal(
                tooltip: 'Velocidad (${speedLabel(rate)})',
                icon: const Icon(Icons.speed_rounded),
                onPressed: toggle,
              );
            }
            return FilledButton.tonalIcon(
              icon: const Icon(Icons.speed_rounded),
              label: Text(speedLabel(rate)),
              onPressed: toggle,
            );
          },
        );
      },
    );
  }

  Widget _tracksMenu({required bool subtitle}) {
    return StreamBuilder<Track>(
      stream: p.stream.track,
      initialData: p.state.track,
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


class _VlcPlaybackSurface extends StatelessWidget {
  const _VlcPlaybackSurface({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    return DropTarget(
      onDragDone: (details) {
        final paths = details.files.map((file) => file.path).toList();
        if (paths.isNotEmpty) app.openFiles(paths);
      },
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final hasMedia = app.currentPath != null;
          return Column(
            children: [
              Expanded(
                child: ColoredBox(
                  color: Colors.black,
                  child: hasMedia
                      ? VlcPlayer(
                          controller: app.vlcController,
                          backgroundColor: Colors.black,
                          fit: switch (app.fit) {
                            BoxFit.contain => VlcVideoFit.contain,
                            BoxFit.fill => VlcVideoFit.fill,
                            _ => VlcVideoFit.cover,
                          },
                        )
                      : Center(
                          child: FilledButton.icon(
                            onPressed: app.pickAndOpen,
                            icon: const Icon(Icons.folder_open_rounded),
                            label: const Text('Abrir archivos'),
                          ),
                        ),
                ),
              ),
              _VlcTransportBar(app: app),
            ],
          );
        },
      ),
    );
  }
}

class _VlcTransportBar extends StatelessWidget {
  const _VlcTransportBar({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VlcPlayerValue>(
      valueListenable: app.vlcController,
      builder: (context, value, _) {
        final cs = Theme.of(context).colorScheme;
        final compact = app.compactBars;
        final floating = app.fullscreen || app.floatingBar;
        final max = value.duration.inMilliseconds > 0
            ? value.duration.inMilliseconds.toDouble() : 1.0;
        final position = value.position.inMilliseconds.toDouble().clamp(0.0, max);
        final volume = value.volume.toDouble().clamp(0.0, 100.0);
        final content = Padding(
          padding: EdgeInsets.fromLTRB( compact ? 14 : 18,
              compact ? 4 : 10, compact ? 14 : 18, compact ? 4 : 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                SizedBox(width: 64, child: Text(fmtDuration(value.position),
                    style: Theme.of(context).textTheme.labelMedium)),
                Expanded(child: M3Slider(
                  style: app.progressStyle,
                  height: compact ? 26 : 34,
                  wavy: app.progressStyle == ProgressStyle.wave,
                  active: value.isPlaying,
                  value: position, max: max,
                  onChanged: value.isSeekable
                      ? (v) => app.seekTo(Duration(milliseconds: v.round()))
                      : null,
                  labelBuilder: (v) => fmtDuration(Duration(milliseconds: v.round())),
                )),
                SizedBox(width: 64, child: Text(fmtDuration(value.duration),
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.labelMedium)),
              ]),
              Row(children: [
                IconButton(
                  tooltip: 'Anterior (P)',
                  onPressed: app.previous,
                  icon: const Icon(Icons.skip_previous_rounded)),
                IconButton.filled(
                  tooltip: value.isPlaying ? 'Pausa (Espacio)' : 'Reproducir (Espacio)',
                  onPressed: app.togglePlay,
                  icon: Icon(value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded)),
                IconButton(
                  tooltip: 'Detener (S)',
                  onPressed: app.stop,
                  icon: const Icon(Icons.stop_rounded)),
                IconButton(
                  tooltip: 'Siguiente (N)',
                  onPressed: app.next,
                  icon: const Icon(Icons.skip_next_rounded)),
                IconButton.filledTonal(
                  tooltip: 'Lista de reproducción (Ctrl+L)',
                  isSelected: app.showPlaylist,
                  onPressed: () => app.setShowPlaylist(!app.showPlaylist),
                  icon: const Icon(Icons.queue_music_rounded)),
                IconButton.outlined(
                  tooltip: 'Repetir (L)',
                  isSelected: app.repeat != XlcRepeat.none,
                  onPressed: app.cycleRepeat,
                  icon: Icon(app.repeat == XlcRepeat.one
                      ? Icons.repeat_one_rounded : Icons.repeat_rounded)),
                IconButton.filledTonal(
                  tooltip: 'Aleatorio (R)',
                  isSelected: app.shuffle,
                  onPressed: app.toggleShuffle,
                  icon: const Icon(Icons.shuffle_rounded)),
                const Spacer(),
                PopupMenuButton<double>(
                  initialValue: value.playbackSpeed,
                  tooltip: 'Velocidad',
                  onSelected: app.setRate,
                  itemBuilder: (_) => [
                    for (final speed in kSpeeds)
                      PopupMenuItem(value: speed, child: Text(speedLabel(speed))),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(speedLabel(value.playbackSpeed)),
                  ),
                ),
                PopupMenuButton<TrackEntry>(
                  tooltip: 'Pista de audio',
                  onSelected: (entry) => entry.onTap(),
                  itemBuilder: (_) => [
                    for (final entry in app.audioEntries())
                      PopupMenuItem(value: entry, child: Text(entry.label)),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.audiotrack_rounded)),
                ),
                PopupMenuButton<TrackEntry>(
                  tooltip: 'Pista de subtítulos',
                  onSelected: (entry) => entry.onTap(),
                  itemBuilder: (_) => [
                    for (final entry in app.subtitleEntries())
                      PopupMenuItem(value: entry, child: Text(entry.label)),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.closed_caption_rounded)),
                ),
                IconButton(
                  tooltip: 'Agregar subtítulos',
                  onPressed: app.pickSubtitle,
                  icon: const Icon(Icons.subtitles_rounded)),
                IconButton(
                  tooltip: 'Silenciar (M)',
                  onPressed: app.toggleMute,
                  icon: Icon(volumeIcon(volume))),
                SizedBox(
                  width: compact ? 76 : 112,
                  child: M3Slider(
                    value: volume, max: 100, height: compact ? 24 : 30,
                    onChanged: app.setVolume,
                    labelBuilder: (v) => '${v.round()} %',
                  )),
                IconButton.filledTonal(
                  tooltip: app.fullscreen
                      ? 'Salir de pantalla completa (Esc)'
                      : 'Pantalla completa (F)',
                  onPressed: app.toggleFullscreen,
                  icon: Icon(app.fullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded)),
              ]),
            ],
          ),
        );
        final shape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.45)),
        );
        final panel = Material(
          color: floating
              ? cs.surfaceContainer.withValues(alpha: 0.78)
              : cs.surfaceContainer,
          shape: shape,
          child: content,
        );
        return Padding(
          padding: floating
              ? EdgeInsets.all(compact ? 10 : 16)
              : EdgeInsets.fromLTRB(12, compact ? 4 : 10, 12, compact ? 6 : 12),
          child: floating
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: panel,
                  ),
                )
              : panel,
        );
      },
    );
  }
}
