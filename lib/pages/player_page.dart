import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../app_state.dart';

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.app});
  final AppState app;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  bool _controlsVisible = true;
  bool _dragging = false;
  double? _scrub;
  double _lastVolume = 100;
  Timer? _hideTimer;

  AppState get app => widget.app;
  get p => app.player;

  @override
  void initState() {
    super.initState();
    _poke();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _poke() {
    if (!_controlsVisible) setState(() => _controlsVisible = true);
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && p.state.playing) setState(() => _controlsVisible = false);
    });
  }

  void _seekBy(int seconds) {
    final target = p.state.position + Duration(seconds: seconds);
    final max = p.state.duration;
    p.seek(target < Duration.zero ? Duration.zero : (target > max ? max : target));
    _poke();
  }

  void _volumeBy(double delta) {
    app.setVolume(p.state.volume + delta);
    _poke();
  }

  void _toggleMute() {
    if (p.state.volume > 0) {
      _lastVolume = p.state.volume;
      app.setVolume(0);
    } else {
      app.setVolume(_lastVolume == 0 ? 100 : _lastVolume);
    }
  }

  static String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): () {
          p.playOrPause();
          _poke();
        },
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _seekBy(-5),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _seekBy(5),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _volumeBy(5),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _volumeBy(-5),
        const SingleActivator(LogicalKeyboardKey.keyM): _toggleMute,
        const SingleActivator(LogicalKeyboardKey.keyF): app.toggleFullscreen,
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (app.fullscreen) app.setFullscreen(false);
        },
        const SingleActivator(LogicalKeyboardKey.keyO, control: true):
            app.pickAndOpen,
      },
      child: Focus(
        autofocus: true,
        child: DropTarget(
          onDragEntered: (_) => setState(() => _dragging = true),
          onDragExited: (_) => setState(() => _dragging = false),
          onDragDone: (d) {
            setState(() => _dragging = false);
            if (d.files.isNotEmpty) app.openFile(d.files.first.path);
          },
          child: ListenableBuilder(
            listenable: app,
            builder: (context, _) {
              final hasVideo = app.currentPath != null;
              return ColoredBox(
                color: hasVideo
                    ? Colors.black
                    : Theme.of(context).colorScheme.surfaceContainerLow,
                child: hasVideo ? _video(context) : _emptyState(context),
              );
            },
          ),
        ),
      ),
    );
  }

  // ───────────────────────── Estado vacío ─────────────────────────

  Widget _emptyState(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(48),
        decoration: BoxDecoration(
          color: _dragging ? cs.primaryContainer.withValues(alpha: 0.5) : null,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: _dragging ? cs.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(36),
              ),
              child: Icon(Icons.movie_creation_rounded,
                  size: 52, color: cs.onPrimaryContainer),
            ),
            const SizedBox(height: 28),
            Text('Aurora Player', style: tt.headlineMedium),
            const SizedBox(height: 8),
            Text(
              _dragging
                  ? 'Suelta el archivo para reproducirlo'
                  : 'Arrastra un video aquí o ábrelo desde tu equipo',
              style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: app.pickAndOpen,
              icon: const Icon(Icons.folder_open_rounded),
              label: const Text('Abrir video'),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final f in ['MP4', 'MKV', 'AVI', 'WEBM', 'MOV', 'FLV'])
                  Chip(label: Text(f), visualDensity: VisualDensity.compact),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── Video + controles ─────────────────────────

  Widget _video(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: _controlsVisible ? MouseCursor.defer : SystemMouseCursors.none,
      onHover: (_) => _poke(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              p.playOrPause();
              _poke();
            },
            onDoubleTap: app.toggleFullscreen,
            child: Video(controller: app.controller, controls: NoVideoControls),
          ),
          IgnorePointer(
            child: Center(
              child: StreamBuilder<bool>(
                stream: p.stream.buffering,
                initialData: p.state.buffering,
                builder: (_, s) => s.data == true
                    ? const CircularProgressIndicator()
                    : const SizedBox.shrink(),
              ),
            ),
          ),
          // Título
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _controlsVisible ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    color: cs.surfaceContainerHigh.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Text(
                        fileNameOf(app.currentPath!),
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
          // Controles
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: IgnorePointer(
              ignoring: !_controlsVisible,
              child: AnimatedOpacity(
                opacity: _controlsVisible ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 920),
                    child: _controlsCard(context),
                  ),
                ),
              ),
            ),
          ),
          if (_dragging)
            IgnorePointer(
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
        ],
      ),
    );
  }

  Widget _controlsCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHigh.withValues(alpha: 0.94),
      elevation: 3,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _progress(),
            Row(
              children: [
                IconButton(
                  tooltip: 'Retroceder 10 s',
                  icon: const Icon(Icons.replay_10_rounded),
                  onPressed: () => _seekBy(-10),
                ),
                StreamBuilder<bool>(
                  stream: p.stream.playing,
                  initialData: p.state.playing,
                  builder: (_, s) {
                    final playing = s.data ?? false;
                    return IconButton.filled(
                      iconSize: 32,
                      tooltip: playing ? 'Pausar (Espacio)' : 'Reproducir (Espacio)',
                      icon: Icon(playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                      onPressed: () {
                        p.playOrPause();
                        _poke();
                      },
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Adelantar 10 s',
                  icon: const Icon(Icons.forward_10_rounded),
                  onPressed: () => _seekBy(10),
                ),
                const SizedBox(width: 8),
                _volume(),
                const Spacer(),
                _speedMenu(),
                const SizedBox(width: 4),
                IconButton.outlined(
                  tooltip: 'Repetir',
                  isSelected: app.loop,
                  selectedIcon: const Icon(Icons.repeat_one_rounded),
                  icon: const Icon(Icons.repeat_rounded),
                  onPressed: app.toggleLoop,
                ),
                const SizedBox(width: 4),
                IconButton.filledTonal(
                  tooltip: app.fullscreen
                      ? 'Salir de pantalla completa (Esc)'
                      : 'Pantalla completa (F)',
                  icon: Icon(app.fullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded),
                  onPressed: app.toggleFullscreen,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _progress() {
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
            final value =
                (_scrub ?? pos.inMilliseconds.toDouble()).clamp(0.0, max).toDouble();
            return Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(_fmt(Duration(milliseconds: value.toInt()))),
                ),
                Expanded(
                  child: Slider(
                    value: value,
                    max: max,
                    onChanged: (v) {
                      setState(() => _scrub = v);
                      _poke();
                    },
                    onChangeEnd: (v) {
                      p.seek(Duration(milliseconds: v.toInt()));
                      setState(() => _scrub = null);
                    },
                  ),
                ),
                SizedBox(
                  width: 56,
                  child: Text(_fmt(dur), textAlign: TextAlign.end),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _volume() {
    return StreamBuilder<double>(
      stream: p.stream.volume,
      initialData: p.state.volume,
      builder: (_, s) {
        final v = (s.data ?? 100.0).clamp(0.0, 100.0).toDouble();
        final icon = v == 0
            ? Icons.volume_off_rounded
            : v < 40
                ? Icons.volume_down_rounded
                : Icons.volume_up_rounded;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Silenciar (M)',
              icon: Icon(icon),
              onPressed: _toggleMute,
            ),
            SizedBox(
              width: 120,
              child: Slider(
                value: v,
                max: 100,
                onChanged: (x) {
                  app.setVolume(x);
                  _poke();
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _speedMenu() {
    return StreamBuilder<double>(
      stream: p.stream.rate,
      initialData: p.state.rate,
      builder: (_, s) {
        final rate = s.data ?? 1.0;
        String label(double r) =>
            '${r == r.roundToDouble() ? r.toStringAsFixed(0) : r}x';
        return MenuAnchor(
          menuChildren: [
            for (final r in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
              MenuItemButton(
                leadingIcon: r == rate
                    ? const Icon(Icons.check_rounded, size: 18)
                    : const SizedBox(width: 18),
                onPressed: () => p.setRate(r),
                child: Text(label(r)),
              ),
          ],
          builder: (context, controller, _) => FilledButton.tonalIcon(
            icon: const Icon(Icons.speed_rounded),
            label: Text(label(rate)),
            onPressed: () =>
                controller.isOpen ? controller.close() : controller.open(),
          ),
        );
      },
    );
  }
}
