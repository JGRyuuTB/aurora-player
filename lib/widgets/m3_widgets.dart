import 'dart:math' as math;

import 'package:flutter/material.dart';

String fmtDuration(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// Icono que cambia con animación Material (escala + giro + fundido).
Widget swapIcon(IconData icon,
    {double? size, Color? color, bool reduceMotion = false}) {
  if (reduceMotion) {
    return Icon(icon, key: ValueKey(icon.codePoint), size: size, color: color);
  }
  return AnimatedSwitcher(
    duration: const Duration(milliseconds: 260),
    switchInCurve: Curves.easeOutBack,
    switchOutCurve: Curves.easeIn,
    transitionBuilder: (child, anim) => RotationTransition(
      turns: Tween<double>(begin: 0.85, end: 1).animate(anim),
      child: ScaleTransition(
        scale: anim,
        child: FadeTransition(opacity: anim, child: child),
      ),
    ),
    child: Icon(icon, key: ValueKey(icon.codePoint), size: size, color: color),
  );
}

// ───────────────────────── Pintor de pista (onda / recta) ─────────────────────────

class _TrackPainter extends CustomPainter {
  _TrackPainter({
    required this.start,
    required this.end,
    required this.buffer,
    required this.showHandle,
    required this.handleWidth,
    required this.handleHeight,
    required this.amplitude,
    required this.phase,
    required this.active,
    required this.inactive,
    required this.bufferColor,
    required this.thickness,
  });

  final double start, end, buffer, handleWidth, handleHeight;
  final double amplitude, phase, thickness;
  final bool showHandle;
  final Color active, inactive, bufferColor;

  static const double wavelength = 34;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final r = thickness / 2;
    final x0 = r + 2;
    final x1 = size.width - r - 2;
    final span = math.max(1.0, x1 - x0);
    double xAt(double f) => x0 + span * f.clamp(0.0, 1.0).toDouble();

    final hx = xAt(end);
    final a0 = xAt(start);
    final gap = showHandle ? handleWidth / 2 + 6 : 5.0;
    final activeEnd = showHandle ? hx - gap : hx;
    final inactiveStart = hx + gap;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = thickness
      ..isAntiAlias = true;

    if (start > 0.001 && a0 - gap > x0) {
      paint.color = inactive;
      canvas.drawLine(Offset(x0, cy), Offset(a0 - gap, cy), paint);
    }

    if (inactiveStart < x1) {
      paint.color = inactive;
      canvas.drawLine(Offset(inactiveStart, cy), Offset(x1, cy), paint);
      final bx = xAt(buffer);
      if (bx > inactiveStart + 1) {
        paint.color = bufferColor;
        canvas.drawLine(Offset(inactiveStart, cy), Offset(bx, cy), paint);
      }
      canvas.drawCircle(Offset(x1, cy), 2, Paint()..color = active);
    }

    if (activeEnd > a0 + 0.5) {
      paint.color = active;
      if (amplitude < 0.1) {
        canvas.drawLine(Offset(a0, cy), Offset(activeEnd, cy), paint);
      } else {
        double yAt(double x) =>
            cy + amplitude * math.sin(x / wavelength * 2 * math.pi - phase);
        final path = Path()..moveTo(a0, yAt(a0));
        for (double x = a0 + 2; x < activeEnd; x += 2) {
          path.lineTo(x, yAt(x));
        }
        path.lineTo(activeEnd, yAt(activeEnd));
        canvas.drawPath(path, paint);
      }
    }

    if (showHandle) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(hx, cy), width: handleWidth, height: handleHeight),
        Radius.circular(handleWidth / 2),
      );
      canvas.drawRRect(rect, Paint()..color = active);
    }
  }

  @override
  bool shouldRepaint(covariant _TrackPainter old) =>
      old.start != start ||
      old.end != end ||
      old.buffer != buffer ||
      old.showHandle != showHandle ||
      old.handleWidth != handleWidth ||
      old.handleHeight != handleHeight ||
      old.amplitude != amplitude ||
      old.phase != phase ||
      old.active != active ||
      old.inactive != inactive ||
      old.bufferColor != bufferColor ||
      old.thickness != thickness;
}

// ───────────────────────── Estilos de la barra de progreso ─────────────────────────

enum ProgressStyle { classic, wave, thread, pill, dots, equalizer, neon }

extension ProgressStyleLabel on ProgressStyle {
  String get label => switch (this) {
        ProgressStyle.classic => 'Clásica',
        ProgressStyle.wave => 'Ola',
        ProgressStyle.thread => 'Hilo',
        ProgressStyle.pill => 'Píldora',
        ProgressStyle.dots => 'Puntos',
        ProgressStyle.equalizer => 'Ecualizador',
        ProgressStyle.neon => 'Neón',
      };
}

class _StyledPainter extends CustomPainter {
  _StyledPainter({
    required this.style,
    required this.frac,
    required this.active,
    required this.track,
    this.pad = 14,
    this.amplitude = 0,
    this.phase = 0,
    this.dragging = false,
  });

  final ProgressStyle style;
  final double frac, pad, amplitude, phase;
  final Color active, track;
  final bool dragging;

  static const double wavelength = 30;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final x0 = pad;
    final x1 = math.max(x0 + 1, size.width - pad);
    final span = x1 - x0;
    final f = frac.clamp(0.0, 1.0).toDouble();
    final hx = x0 + span * f;
    final fill = Paint()..isAntiAlias = true;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    RRect rr(double l, double t, double r, double b, double rad) =>
        RRect.fromLTRBR(l, t, r, b, Radius.circular(rad));

    switch (style) {
      case ProgressStyle.classic:
        final t = math.min(14.0, size.height * 0.36);
        const gap = 7.0;
        if (hx - gap > x0) {
          canvas.drawRRect(
              rr(x0, cy - t / 2, hx - gap, cy + t / 2, t / 2), fill..color = active);
        }
        if (x1 > hx + gap) {
          canvas.drawRRect(
              rr(hx + gap, cy - t / 2, x1, cy + t / 2, t / 2),
              fill..color = active.withValues(alpha: 0.18));
          canvas.drawCircle(Offset(x1 - t / 2, cy), 2.5, fill..color = active);
        }
        final dh = math.min(size.height - 2, t + 16);
        canvas.drawRRect(
            rr(hx - (dragging ? 2 : 2), cy - dh / 2, hx + 2, cy + dh / 2, 2),
            fill..color = active);
      case ProgressStyle.wave:
        const gap = 3.0;
        line
          ..strokeWidth = 2
          ..color = track;
        canvas.drawLine(Offset(hx, cy), Offset(x1, cy), line);
        line
          ..strokeWidth = 3.5
          ..color = active;
        final end = hx - gap;
        if (end > x0) {
          if (amplitude < 0.1) {
            canvas.drawLine(Offset(x0, cy), Offset(end, cy), line);
          } else {
            double yAt(double x) =>
                cy + amplitude * math.sin(x / wavelength * 2 * math.pi - phase);
            final path = Path()..moveTo(x0, yAt(x0));
            for (double x = x0 + 2; x < end; x += 2) {
              path.lineTo(x, yAt(x));
            }
            path.lineTo(end, yAt(end));
            canvas.drawPath(path, line);
          }
        }
        final dh = math.min(size.height - 2, 26.0);
        canvas.drawRRect(
            rr(hx - 1.75, cy - dh / 2, hx + 1.75, cy + dh / 2, 2),
            fill..color = active);
      case ProgressStyle.thread:
        line
          ..strokeWidth = 2
          ..color = track;
        canvas.drawLine(Offset(x0, cy), Offset(x1, cy), line);
        line.color = active;
        canvas.drawLine(Offset(x0, cy), Offset(hx, cy), line);
        canvas.drawCircle(Offset(hx, cy), dragging ? 7 : 5, fill..color = active);
      case ProgressStyle.pill:
        final t = math.min(24.0, size.height * 0.6);
        final capsule = rr(x0, cy - t / 2, x1, cy + t / 2, t / 2);
        canvas.drawRRect(capsule, fill..color = track);
        canvas.save();
        canvas.clipRRect(capsule);
        canvas.drawRect(
            Rect.fromLTRB(x0, cy - t / 2, hx, cy + t / 2), fill..color = active);
        canvas.restore();
      case ProgressStyle.dots:
        final n = math.max(2, (span / 20).floor() + 1);
        final cur = (f * (n - 1)).round();
        for (var i = 0; i < n; i++) {
          final x = x0 + span * i / (n - 1);
          if (i == cur) {
            canvas.drawCircle(Offset(x, cy), dragging ? 8 : 6.5, fill..color = active);
          } else {
            canvas.drawCircle(
                Offset(x, cy), 3, fill..color = i < cur ? active : track);
          }
        }
      case ProgressStyle.equalizer:
        final n = math.max(2, (span / 7).floor() + 1);
        final maxH = size.height - 4;
        for (var i = 0; i < n; i++) {
          final r = ((math.sin(i * 12.9898) * 43758.5453) % 1).abs();
          final h = maxH * (0.28 + 0.72 * r);
          final x = x0 + span * i / (n - 1);
          fill.color = (i / (n - 1)) <= f ? active : track;
          canvas.drawRRect(rr(x - 1.5, cy - h / 2, x + 1.5, cy + h / 2, 1.5), fill);
        }
      case ProgressStyle.neon:
        line
          ..strokeWidth = 8
          ..color = track;
        canvas.drawLine(Offset(x0, cy), Offset(x1, cy), line);
        if (hx > x0) {
          final light = Color.lerp(active, Colors.white, 0.7)!;
          final glow = Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 14
            ..color = active.withValues(alpha: 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
          canvas.drawLine(Offset(x0, cy), Offset(hx, cy), glow);
          line
            ..strokeWidth = 8
            ..color = active
            ..shader = LinearGradient(colors: [active, light]).createShader(
                Rect.fromLTRB(x0, cy - 4, math.max(hx, x0 + 1), cy + 4));
          canvas.drawLine(Offset(x0, cy), Offset(hx, cy), line);
          line.shader = null;
        }
        canvas.drawCircle(Offset(hx, cy), dragging ? 18 : 15,
            fill..color = active.withValues(alpha: 0.3));
        canvas.drawCircle(
            Offset(hx, cy),
            8,
            Paint()
              ..color = Colors.white
              ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2));
    }
  }

  @override
  bool shouldRepaint(covariant _StyledPainter old) => true;
}

/// Vista previa estática de un estilo (tarjetas de Ajustes).
class ProgressStylePreview extends StatelessWidget {
  const ProgressStylePreview({
    super.key,
    required this.style,
    this.frac = 0.6,
    this.height = 40,
    this.color,
  });
  final ProgressStyle style;
  final double frac, height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = color ?? cs.primary;
    return SizedBox(
      height: height,
      child: CustomPaint(
        size: Size.infinite,
        painter: _StyledPainter(
          style: style,
          frac: frac,
          active: c,
          track: cs.onSurfaceVariant.withValues(alpha: 0.3),
          pad: 14,
          amplitude: style == ProgressStyle.wave ? 3.5 : 0,
        ),
      ),
    );
  }
}

// ───────────────────────── Slider Material 3 (recto u ondulado) ─────────────────────────

class M3Slider extends StatefulWidget {
  const M3Slider({
    super.key,
    required this.value,
    required this.max,
    this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.buffered = 0,
    this.wavy = false,
    this.active = true,
    this.height = 40,
    this.thickness = 4,
    this.labelBuilder,
    this.style,
  });

  /// Si no es nulo, dibuja la barra con ese estilo (barra de reproducción).
  final ProgressStyle? style;
  final double value, max, buffered;
  final ValueChanged<double>? onChanged, onChangeStart, onChangeEnd;
  final bool wavy;

  /// Si es `true` la onda se anima; al pausar se aplana suavemente.
  final bool active;
  final double height, thickness;
  final String Function(double value)? labelBuilder;

  @override
  State<M3Slider> createState() => _M3SliderState();
}

class _M3SliderState extends State<M3Slider> with TickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600));
  late final AnimationController _amp = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 400));

  final _bubbleCtl = OverlayPortalController();
  final _link = LayerLink();
  bool _dragging = false;
  bool _hover = false;
  double _frac = 0;
  double _hoverFrac = 0;

  @override
  void initState() {
    super.initState();
    if (widget.wavy && widget.active) {
      _amp.value = 1;
      _wave.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant M3Slider old) {
    super.didUpdateWidget(old);
    if (widget.wavy && widget.active != old.active) {
      if (widget.active) {
        _wave.repeat();
        _amp.animateTo(1, curve: Curves.easeOutCubic);
      } else {
        _amp.animateTo(0, curve: Curves.easeInCubic).whenComplete(() {
          if (mounted && !widget.active) _wave.stop();
        });
      }
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    _amp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final pad = widget.style != null ? 14.0 : widget.thickness / 2 + 2;
      final inner = math.max(1.0, w - 2 * pad);
      double fracAt(double dx) =>
          ((dx - pad) / inner).clamp(0.0, 1.0).toDouble();
      final maxV = widget.max <= 0 ? 1.0 : widget.max;
      final targetFrac = _dragging
          ? _frac
          : (widget.value / maxV).clamp(0.0, 1.0).toDouble();
      final bufFrac = (widget.buffered / maxV).clamp(0.0, 1.0).toDouble();

      void begin(double dx) {
        _frac = fracAt(dx);
        setState(() => _dragging = true);
        widget.onChangeStart?.call(_frac * maxV);
        widget.onChanged?.call(_frac * maxV);
      }

      void update(double dx) {
        _frac = fracAt(dx);
        setState(() {});
        widget.onChanged?.call(_frac * maxV);
      }

      void end() {
        if (!_dragging) return;
        setState(() => _dragging = false);
        widget.onChangeEnd?.call(_frac * maxV);
      }

      final bubbleFrac = _dragging ? _frac : _hoverFrac;
      final showBubble = widget.labelBuilder != null && (_dragging || _hover);
      final bx = pad + inner * bubbleFrac;

      if (widget.labelBuilder != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (showBubble && !_bubbleCtl.isShowing) {
            _bubbleCtl.show();
          } else if (!showBubble && _bubbleCtl.isShowing) {
            _bubbleCtl.hide();
          }
        });
      }

      return CompositedTransformTarget(
        link: _link,
        child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        onHover: (e) => setState(() => _hoverFrac = fracAt(e.localPosition.dx)),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (d) => begin(d.localPosition.dx),
          onPanUpdate: (d) => update(d.localPosition.dx),
          onPanEnd: (_) => end(),
          onPanCancel: end,
          child: SizedBox(
            height: widget.height,
            width: w,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: targetFrac),
                    duration: _dragging
                        ? Duration.zero
                        : const Duration(milliseconds: 240),
                    curve: Curves.linear,
                    builder: (context, f, _) => TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                          end: _dragging ? 2.5 : (_hover ? 5.0 : 4.0)),
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOut,
                      builder: (context, hw, _) => AnimatedBuilder(
                        animation: Listenable.merge([_wave, _amp]),
                        builder: (context, _) => CustomPaint(
                          painter: widget.style != null
                              ? _StyledPainter(
                                  style: widget.style!,
                                  frac: f,
                                  active: cs.primary,
                                  track: cs.onSurfaceVariant
                                      .withValues(alpha: 0.3),
                                  pad: 14,
                                  amplitude: widget.wavy ? 3.5 * _amp.value : 0,
                                  phase: _wave.value * 2 * math.pi,
                                  dragging: _dragging,
                                )
                              : _TrackPainter(
                            start: 0,
                            end: f,
                            buffer: bufFrac,
                            showHandle: true,
                            handleWidth: hw,
                            handleHeight: math.max(20.0, widget.height - 10),
                            amplitude: widget.wavy ? 3.0 * _amp.value : 0,
                            phase: _wave.value * 2 * math.pi,
                            active: cs.primary,
                            inactive: cs.secondaryContainer,
                            bufferColor: cs.primary.withValues(alpha: 0.35),
                            thickness: widget.thickness,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.labelBuilder != null)
                  OverlayPortal(
                    controller: _bubbleCtl,
                    overlayChildBuilder: (ctx) {
                      // La burbuja vive en el Overlay: nunca la recorta la barra
                      // y se mantiene dentro de los bordes de la ventana.
                      final box = context.findRenderObject() as RenderBox?;
                      final screenW = MediaQuery.of(ctx).size.width;
                      var dx = bx - 34;
                      if (box != null && box.hasSize) {
                        final gx = box.localToGlobal(Offset.zero).dx;
                        dx = (gx + bx - 34).clamp(8.0, math.max(8.0, screenW - 76)) - gx;
                      }
                      return CompositedTransformFollower(
                        link: _link,
                        showWhenUnlinked: false,
                        targetAnchor: Alignment.topLeft,
                        followerAnchor: Alignment.bottomLeft,
                        offset: Offset(dx, -4),
                        child: IgnorePointer(
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Container(
                              width: 68,
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              decoration: BoxDecoration(
                                color: cs.inverseSurface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                widget.labelBuilder!(bubbleFrac * maxV),
                                textAlign: TextAlign.center,
                                style: tt.labelMedium
                                    ?.copyWith(color: cs.onInverseSurface),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ),
        ),
      );
    });
  }
}

// ───────────────────────── Barra de progreso Material 3 ─────────────────────────

class M3LinearProgress extends StatefulWidget {
  const M3LinearProgress({
    super.key,
    this.value,
    this.wavy = true,
    this.height = 10,
    this.thickness = 4,
  });

  /// `null` = indeterminada.
  final double? value;
  final bool wavy;
  final double height, thickness;

  @override
  State<M3LinearProgress> createState() => _M3LinearProgressState();
}

class _M3LinearProgressState extends State<M3LinearProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final indeterminate = widget.value == null;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: widget.value ?? 0),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        builder: (context, v, _) => AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(_c.value);
            final s = indeterminate ? math.max(0.0, t * 1.5 - 0.5) : 0.0;
            final e = indeterminate
                ? math.min(1.0, t * 1.5)
                : v.clamp(0.0, 1.0).toDouble();
            return CustomPaint(
              painter: _TrackPainter(
                start: s,
                end: e,
                buffer: 0,
                showHandle: false,
                handleWidth: 0,
                handleHeight: 0,
                amplitude: widget.wavy ? 2.5 : 0,
                phase: _c.value * 2 * math.pi,
                active: cs.primary,
                inactive: cs.secondaryContainer,
                bufferColor: Colors.transparent,
                thickness: widget.thickness,
              ),
            );
          },
        ),
      ),
    );
  }
}

// ───────────────────────── Botón play/pausa con morfismo ─────────────────────────

class MorphPlayButton extends StatefulWidget {
  const MorphPlayButton({
    super.key,
    required this.playing,
    required this.onPressed,
    this.size = 56,
    this.tooltip,
  });

  final bool playing;
  final VoidCallback onPressed;
  final double size;
  final String? tooltip;

  @override
  State<MorphPlayButton> createState() => _MorphPlayButtonState();
}

class _MorphPlayButtonState extends State<MorphPlayButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _icon = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: widget.playing ? 1 : 0);
  bool _down = false;

  @override
  void didUpdateWidget(covariant MorphPlayButton old) {
    super.didUpdateWidget(old);
    if (widget.playing != old.playing) {
      widget.playing ? _icon.forward() : _icon.reverse();
    }
  }

  @override
  void dispose() {
    _icon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: widget.tooltip ?? '',
      child: AnimatedScale(
        scale: _down ? 0.88 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: Material(
          color: cs.primary,
          animationDuration: const Duration(milliseconds: 380),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(widget.playing ? 18 : widget.size / 2),
          ),
          child: InkWell(
            onTap: widget.onPressed,
            onHighlightChanged: (v) => setState(() => _down = v),
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: Center(
                child: AnimatedIcon(
                  icon: AnimatedIcons.play_pause,
                  progress: _icon,
                  color: cs.onPrimary,
                  size: widget.size * 0.54,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Ecualizador animado ─────────────────────────

class EqualizerBars extends StatefulWidget {
  const EqualizerBars(
      {super.key, required this.animating, required this.color, this.size = 20});
  final bool animating;
  final Color color;
  final double size;

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.animating) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant EqualizerBars old) {
    super.didUpdateWidget(old);
    if (widget.animating && !_c.isAnimating) _c.repeat();
    if (!widget.animating && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: widget.size / 5,
                height: widget.animating
                    ? widget.size *
                        (0.25 +
                            0.75 *
                                (0.5 +
                                    0.5 *
                                        math.sin(2 *
                                            math.pi *
                                            (_c.value + i * 0.33))))
                    : widget.size * 0.35,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Insignia que pulsa ─────────────────────────

class PulsingBadge extends StatefulWidget {
  const PulsingBadge({super.key, required this.icon, this.size = 112});
  final IconData icon;
  final double size;

  @override
  State<PulsingBadge> createState() => _PulsingBadgeState();
}

class _PulsingBadgeState extends State<PulsingBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2800))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = widget.size;
    return SizedBox(
      width: s * 1.7,
      height: s * 1.7,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          Widget ring(double t) => Container(
                width: s,
                height: s,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(s * 0.32),
                  border: Border.all(
                    color: cs.primary.withValues(alpha: 0.28 * (1 - t)),
                    width: 2,
                  ),
                ),
              );
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(scale: 1 + 0.5 * _c.value, child: ring(_c.value)),
              Transform.scale(
                  scale: 1 + 0.5 * ((_c.value + 0.5) % 1),
                  child: ring((_c.value + 0.5) % 1)),
              Transform.translate(
                offset: Offset(0, -4 * math.sin(2 * math.pi * _c.value)),
                child: XlcLogo(size: s),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ───────────────────────── Entrada con fundido + deslizamiento ─────────────────────────

class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.from = const Offset(24, 0),
    this.scaleFrom = 0.97,
  });
  final Widget child;
  final int index;
  final Offset from;
  final double scaleFrom;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 350 + math.min(index, 10) * 45),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        final v = t.clamp(0.0, 1.0).toDouble();
        final s = scaleFrom + (1.0 - scaleFrom) * v;
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(from.dx * (1 - v), from.dy * (1 - v)),
            child: Transform.scale(scale: s, child: child),
          ),
        );
      },
      child: child,
    );
  }
}

// ───────────────────────── Logotipo "X" de XLC M3 Player ─────────────────────────

/// Logo de XLC: una "X" grande en neón (verde, cian y azul) sobre fondo negro.
class XlcMarkPainter extends CustomPainter {
  XlcMarkPainter({this.background = true});
  final bool background;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 1024;
    Offset o(double px, double py) => Offset(px * k, py * k);
    final area = Rect.fromLTRB(190 * k, 190 * k, 834 * k, 834 * k);

    if (background) {
      final bg = RRect.fromRectAndRadius(
        Rect.fromLTRB(56 * k, 56 * k, 968 * k, 968 * k),
        Radius.circular(236 * k),
      );
      canvas.drawRRect(
        bg,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF10141C), Color(0xFF000000)],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );
      canvas.drawRRect(
        bg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * k
          ..color = const Color(0x22FFFFFF),
      );
    }

    Paint bar(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * k;

    const g1 = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF00FF88), Color(0xFF00E5FF)],
    );
    const g2 = LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [Color(0xFF2E6CFF), Color(0xFF00E5FF)],
    );

    // Resplandor neón
    if (size.width >= 40) {
      final glow = MaskFilter.blur(BlurStyle.normal, 26 * k);
      canvas.drawLine(o(250, 250), o(774, 774),
          bar(230)..shader = g1.createShader(area)..maskFilter = glow);
      canvas.drawLine(o(774, 250), o(250, 774),
          bar(230)..shader = g2.createShader(area)..maskFilter = glow);
    }
    // "\" verde -> cian
    canvas.drawLine(
        o(250, 250), o(774, 774), bar(210)..shader = g1.createShader(area));
    // "/" azul -> cian con halo oscuro (efecto entrelazado)
    canvas.drawLine(
        o(774, 250), o(250, 774), bar(268)..color = const Color(0xFF04060A));
    canvas.drawLine(
        o(774, 250), o(250, 774), bar(210)..shader = g2.createShader(area));
  }

  @override
  bool shouldRepaint(covariant XlcMarkPainter old) =>
      old.background != background;
}

class XlcLogo extends StatelessWidget {
  const XlcLogo({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: XlcMarkPainter(background: true),
      );
}
