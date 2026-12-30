import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

enum Effect { none, rain, storm, sun }

Effect effectFor(int code, bool isDay) {
  if (code >= 95) return Effect.storm;
  if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return Effect.rain;
  if (code <= 2 && isDay) return Effect.sun;
  return Effect.none;
}

// Pas d'animation si l'utilisateur les a désactivées dans Android.
bool _reduced(BuildContext c) => MediaQuery.of(c).disableAnimations;

/// Pluie sur tout l'écran (avec des éclairs pour l'orage), derrière les cartes.
class RainOverlay extends StatefulWidget {
  final int code;
  const RainOverlay({super.key, required this.code});
  @override
  State<RainOverlay> createState() => _RainOverlayState();
}

class _RainOverlayState extends State<RainOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
  AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fx = effectFor(widget.code, true);
    if ((fx != Effect.rain && fx != Effect.storm) || _reduced(context)) {
      return const SizedBox.shrink();
    }
    final n = widget.code >= 95 ? 120 : widget.code >= 80 ? 100 : widget.code >= 61 ? 75 : 40;
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            size: Size.infinite,
            painter: _RainPainter(_c.value, n, fx == Effect.storm),
          ),
        ),
      ),
    );
  }
}

class _RainPainter extends CustomPainter {
  final double t; // avancement de l'animation, de 0 à 1
  final int n;
  final bool storm;
  _RainPainter(this.t, this.n, this.storm);

  // x, phase, tours par cycle (entier : pas de saut), longueur
  static final _seeds = () {
    final r = math.Random(11);
    return List.generate(130, (_) => [r.nextDouble(), r.nextDouble(), 5.0 + r.nextInt(4), 14 + r.nextDouble() * 14]);
  }();

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = Colors.white.withAlpha(storm ? 130 : 100)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n; i++) {
      final d = _seeds[i];
      final prog = (t * d[2] + d[1]) % 1.0;
      final len = d[3];
      final y = prog * (s.height + len) - len;
      final x = d[0] * (s.width + 80) - 40 - prog * s.height * 0.10;
      canvas.drawLine(Offset(x, y), Offset(x - len * 0.2, y + len), p);
    }
    if (storm) {
      final v = t;
      final flash = (v > 0.30 && v < 0.315) || (v > 0.335 && v < 0.345) || (v > 0.78 && v < 0.79);
      if (flash) canvas.drawRect(Offset.zero & s, Paint()..color = Colors.white.withAlpha(60));
    }
  }

  @override
  bool shouldRepaint(covariant _RainPainter old) => true;
}

/// Halo lumineux et rayons qui tournent autour de l'icône du soleil.
class SunHalo extends StatefulWidget {
  final bool active;
  final Widget child;
  const SunHalo({super.key, required this.active, required this.child});
  @override
  State<SunHalo> createState() => _SunHaloState();
}

class _SunHaloState extends State<SunHalo> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
  AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || _reduced(context)) return widget.child;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned(
          left: -46, right: -46, top: -46, bottom: -46,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => CustomPaint(painter: _HaloPainter(_c.value)),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _HaloPainter extends CustomPainter {
  final double t;
  _HaloPainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r0 = math.min(s.width, s.height) / 2;
    final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi * 4);
    final glow = Paint()
      ..shader = const RadialGradient(colors: [Color(0x55FFE08A), Color(0x00FFE08A)])
          .createShader(Rect.fromCircle(center: c, radius: r0));
    canvas.drawCircle(c, r0 * (0.92 + 0.08 * pulse), glow);
    final ray = Paint()
      ..color = const Color(0xAAFFE9A8)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final a = i * 2 * math.pi / 12 + t * 2 * math.pi / 12; // 12 rayons : rotation sans saut
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * (r0 * 0.58), c + d * (r0 * (0.72 + 0.08 * pulse)), ray);
    }
  }

  @override
  bool shouldRepaint(covariant _HaloPainter old) => true;
}