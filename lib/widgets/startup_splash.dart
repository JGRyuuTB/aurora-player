import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'm3_widgets.dart';

/// Animación de inicio: el hexágono se traza, aparece la X, brillo y título.
class StartupSplash extends StatefulWidget {
  const StartupSplash({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 3200))
      ..forward().whenComplete(_finish);
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _seg(double t, double a, double b, [Curve curve = Curves.easeInOutCubic]) =>
      curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0).toDouble());

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final ring = _seg(t, 0.0, 0.42);
          final x = _seg(t, 0.30, 0.62, Curves.easeOutCubic);
          final glow = _seg(t, 0.08, 0.55) * (0.8 + 0.2 * math.sin(t * 16));
          final text = _seg(t, 0.55, 0.82);
          final out = 1 - _seg(t, 0.88, 1.0, Curves.easeIn);
          final zoom = 1 + 0.10 * _seg(t, 0.85, 1.0, Curves.easeIn);
          return Opacity(
            opacity: out,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  radius: 0.9,
                  colors: [Color(0xFF151A24), Color(0xFF05070A)],
                ),
              ),
              child: Center(
                child: Transform.scale(
                  scale: zoom,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 240,
                        height: 240,
                        child: CustomPaint(
                          painter: XlcMarkPainter(ring: ring, x: x, glow: glow),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Opacity(
                        opacity: text,
                        child: Text(
                          'XLC M3 PLAYER',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 14 - 9 * text,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Opacity(
                        opacity: text,
                        child: SizedBox(
                          width: 240,
                          height: 4,
                          child: CustomPaint(
                              painter: _SweepPainter((t * 2.2) % 1.0)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SweepPainter extends CustomPainter {
  _SweepPainter(this.pos);
  final double pos;

  @override
  void paint(Canvas canvas, Size size) {
    final track = RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(2));
    canvas.drawRRect(track, Paint()..color = Colors.white.withValues(alpha: 0.10));
    final w = size.width * 0.35;
    final x = (size.width + w) * pos - w;
    canvas.save();
    canvas.clipRRect(track);
    canvas.drawRect(
      Rect.fromLTWH(x, 0, w, size.height),
      Paint()
        ..shader = const LinearGradient(colors: [
          Color(0x003DA5FF),
          Color(0xFF3DA5FF),
          Color(0x003DA5FF),
        ]).createShader(Rect.fromLTWH(x, 0, w, size.height)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SweepPainter old) => old.pos != pos;
}
