import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../settings/strings.dart';

/// Trajet du soleil entre le lever et le coucher, avec sa position actuelle.
class SunArcCard extends StatefulWidget {
  final DateTime sunrise, sunset;
  final String Function(DateTime) fmt;
  const SunArcCard({super.key, required this.sunrise, required this.sunset, required this.fmt});
  @override
  State<SunArcCard> createState() => _SunArcCardState();
}

class _SunArcCardState extends State<SunArcCard> with TickerProviderStateMixin {
  late final AnimationController _enter =
  AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward();
  late final AnimationController _pulse =
  AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);

  @override
  void dispose() {
    _enter.dispose();
    _pulse.dispose();
    super.dispose();
  }

  double get _progress {
    final total = widget.sunset.difference(widget.sunrise).inSeconds;
    if (total <= 0) return 0;
    return (DateTime.now().difference(widget.sunrise).inSeconds / total).clamp(0.0, 1.0);
  }

  bool get _night {
    final now = DateTime.now();
    return now.isBefore(widget.sunrise) || now.isAfter(widget.sunset);
  }

  String _dur(Duration d) {
    final m = d.inMinutes % 60;
    return d.inHours > 0 ? '${d.inHours} h ${m.toString().padLeft(2, '0')} min' : '$m min';
  }

  String get _status {
    final now = DateTime.now();
    if (now.isBefore(widget.sunrise)) return tr('sun_left_rise', {'t': _dur(widget.sunrise.difference(now))});
    if (now.isAfter(widget.sunset)) return tr('sun_night');
    return tr('sun_left_set', {'t': _dur(widget.sunset.difference(now))});
  }

  Widget _time(IconData icon, String label, String value, CrossAxisAlignment al) {
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: al, children: [
      Row(children: [Icon(icon, size: 18, color: Colors.white70), const SizedBox(width: 6), Text(label, style: t.bodySmall)]),
      Text(value, style: t.titleSmall),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final reduced = MediaQuery.of(context).disableAnimations;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('sun_title'), style: t.titleMedium),
      const SizedBox(height: 8),
      SizedBox(
        height: 112,
        width: double.infinity,
        child: ListenableBuilder(
          listenable: Listenable.merge([_enter, _pulse]),
          builder: (context, _) => CustomPaint(
            painter: _ArcPainter(
              progress: _progress,
              night: _night,
              enter: reduced ? 1.0 : _enter.value,
              pulse: reduced ? 0.5 : _pulse.value,
            ),
          ),
        ),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        _time(Icons.wb_twilight, tr('sunrise'), widget.fmt(widget.sunrise), CrossAxisAlignment.start),
        _time(Icons.nights_stay_outlined, tr('sunset'), widget.fmt(widget.sunset), CrossAxisAlignment.end),
      ]),
      const SizedBox(height: 8),
      Center(child: Text(_status, style: t.bodyMedium)),
    ]);
  }
}

class _ArcPainter extends CustomPainter {
  final double progress;
  final bool night;
  final double enter, pulse; // valeurs de 0 à 1
  _ArcPainter({required this.progress, required this.night, required this.enter, required this.pulse});

  Offset _at(Size s, double th) {
    final cx = s.width / 2, base = s.height - 14, rx = s.width / 2 - 18, ry = s.height - 34;
    return Offset(cx - rx * math.cos(th), base - ry * math.sin(th));
  }

  @override
  void paint(Canvas canvas, Size s) {
    final base = s.height - 14;
    canvas.drawLine(Offset(8, base), Offset(s.width - 8, base), Paint()..color = Colors.white38..strokeWidth = 1.2);

    // trajectoire en pointillés
    final track = Path();
    for (var i = 0; i <= 60; i++) {
      final o = _at(s, math.pi * i / 60);
      i == 0 ? track.moveTo(o.dx, o.dy) : track.lineTo(o.dx, o.dy);
    }
    final dash = Paint()..color = Colors.white54..style = PaintingStyle.stroke..strokeWidth = 1.6;
    for (final m in track.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), dash);
      }
    }

    // le soleil avance du lever jusqu'à sa position actuelle
    final p = progress * Curves.easeOutCubic.transform(enter);
    final th = math.pi * p;
    if (p > 0.01) {
      final done = Path();
      for (var i = 0; i <= 40; i++) {
        final o = _at(s, th * i / 40);
        i == 0 ? done.moveTo(o.dx, o.dy) : done.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(done, Paint()..color = const Color(0xFFFFC53D)..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round);
    }

    final pos = _at(s, th);
    final warm = Color.lerp(const Color(0xFFFF8A3D), const Color(0xFFFFD54F), math.sin(th).clamp(0.0, 1.0))!;
    if (night) {
      canvas.drawCircle(pos, 8, Paint()..color = Colors.white54..style = PaintingStyle.stroke..strokeWidth = 2);
    } else {
      final gr = 16 + 6 * pulse;
      canvas.drawCircle(pos, gr, Paint()..shader = RadialGradient(colors: [warm.withAlpha(150), warm.withAlpha(0)]).createShader(Rect.fromCircle(center: pos, radius: gr)));
      canvas.drawCircle(pos, 9, Paint()..color = warm);
    }
  }

  @override
  bool shouldRepaint(covariant _ArcPainter old) => true;
}