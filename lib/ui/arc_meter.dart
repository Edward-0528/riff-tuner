import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../tuner/tuner_controller.dart';
import 'meter_motion.dart';
import 'theme.dart';

/// The arc, its bead, and the dial in the middle that carries the note.
/// Drawn in a fixed 350×360 box.
class ArcMeter extends StatelessWidget {
  const ArcMeter({super.key, required this.controller, required this.motion});

  final TunerController controller;
  final MeterMotion motion;

  static const size = Size(350, 360);
  static const centre = Offset(175, 200);
  static const radius = 156.0;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final phase = c.phase;
    final good =
        phase == TunerPhase.hold ||
        phase == TunerPhase.locked ||
        phase == TunerPhase.allTuned;
    final noteColor = good ? green : text;
    final abs = c.cents.abs().round();
    final centsText = !c.active
        ? (phase == TunerPhase.allTuned ? '±0' : '– –')
        : (abs == 0 ? '±0' : '${c.cents < 0 ? '−' : '+'}$abs');

    return SizedBox.fromSize(
      size: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _ArcPainter(motion, c)),
            ),
          ),
          // The dial.
          Positioned(
            left: centre.dx - 106,
            top: centre.dy - 106,
            width: 212,
            height: 212,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  center: Alignment(0, -0.56),
                  radius: 0.9,
                  colors: [
                    Color(0xFF20242C),
                    Color(0xFF14161B),
                    Color(0xFF0F1114),
                  ],
                  stops: [0, 0.55, 1],
                ),
                border: Border.all(color: hairline()),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x8C000000),
                    blurRadius: 60,
                    offset: Offset(0, 30),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 250),
                        style: display(
                          112,
                          weight: 800,
                          color: noteColor,
                          height: 0.92,
                          spacing: -4,
                        ),
                        child: Text(c.target.name),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 5, bottom: 12),
                        child: Text(
                          '${c.target.octave}',
                          style: display(26, color: dim),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 250),
                        style: mono(22, weight: 700, color: noteColor),
                        child: Text(centsText),
                      ),
                      const SizedBox(width: 5),
                      Text('cents', style: body(13, color: dim)),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    c.active
                        ? '${c.frequency.toStringAsFixed(1)} Hz'
                        : '– – – Hz',
                    style: mono(11, color: dim),
                  ),
                ],
              ),
            ),
          ),
          // Hold ring and lock pulse sit on top of the dial.
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _HoldPainter(motion, c)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Offset _onArc(double scale, double r) {
  final a = scale * 120 * math.pi / 180;
  return ArcMeter.centre + Offset(r * math.sin(a), -r * math.cos(a));
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.motion, this.c) : super(repaint: motion);

  final MeterMotion motion;
  final TunerController c;

  static const _majors = [-50, -20, -10, -5, 0, 5, 10, 20, 50];
  static const _labelled = [-50, -20, -5, 5, 20, 50];
  static final Map<int, TextPainter> _labels = {};

  @override
  void paint(Canvas canvas, Size size) {
    const r = ArcMeter.radius;
    final rect = Rect.fromCircle(center: ArcMeter.centre, radius: r);
    final phase = c.phase;
    final inTune =
        c.active && motion.cents.abs() <= TunerController.inTuneCents;
    final done = phase == TunerPhase.allTuned;

    // Ticks: fine every 2 cents, heavier at the labelled values.
    final fine = Paint()
      ..color = hairline(0.2)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final major = Paint()
      ..color = hairline(0.55)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var cents = -50; cents <= 50; cents += 2) {
      if (_majors.contains(cents)) continue;
      final s = meterScale(cents.toDouble());
      canvas.drawLine(_onArc(s, r + 13), _onArc(s, r + 18), fine);
    }
    for (final cents in _majors) {
      final s = meterScale(cents.toDouble());
      canvas.drawLine(
        _onArc(s, r + 13),
        _onArc(s, r + (cents == 0 ? 26 : 22)),
        major,
      );
    }
    for (final cents in _labelled) {
      final tp = _labels[cents] ??= TextPainter(
        text: TextSpan(
          text: '${cents > 0 ? '+' : '−'}${cents.abs()}',
          style: mono(11, color: dim),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final p = _onArc(meterScale(cents.toDouble()), r + 36);
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }

    Paint stroke(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    const start = -math.pi / 2 - 120 * math.pi / 180;
    canvas.drawArc(
      rect,
      start,
      240 * math.pi / 180,
      false,
      stroke(hairline(0.07)),
    );

    // The in-tune window.
    final zone = meterScale(TunerController.inTuneCents) * 120 * math.pi / 180;
    canvas.drawArc(
      rect,
      -math.pi / 2 - zone,
      2 * zone,
      false,
      stroke(inTune || done ? green : greenTint(0.38)),
    );

    if (done) return;

    final color = !c.active ? mute : (inTune ? green : text);
    final s = meterScale(motion.cents);

    // How far off, as a bar from the centre out to the bead.
    if (c.active && !inTune && s.abs() > 0.012) {
      final sweep = s * 120 * math.pi / 180;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        stroke(color.withValues(alpha: 0.28)),
      );
    }

    if (motion.moving) {
      canvas.drawCircle(
        _onArc(meterScale(motion.trail2), r),
        6,
        Paint()..color = color.withValues(alpha: 0.2),
      );
      canvas.drawCircle(
        _onArc(meterScale(motion.trail1), r),
        8,
        Paint()..color = color.withValues(alpha: 0.4),
      );
    }

    final bead = _onArc(s, r);
    if (c.active) {
      canvas.drawCircle(
        bead,
        22,
        Paint()
          ..color = color.withValues(alpha: inTune ? 0.75 : 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    canvas.drawCircle(bead, 11, Paint()..color = color);
    canvas.drawCircle(bead, 4, Paint()..color = bg);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => true;
}

class _HoldPainter extends CustomPainter {
  _HoldPainter(this.motion, this.c) : super(repaint: motion);

  final MeterMotion motion;
  final TunerController c;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 106.0;
    if (motion.hold > 0.01) {
      canvas.drawArc(
        Rect.fromCircle(center: ArcMeter.centre, radius: r),
        -math.pi / 2,
        2 * math.pi * motion.hold.clamp(0.0, 1.0),
        false,
        Paint()
          ..color = green
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    // A ring that keeps radiating while the string stays locked.
    if (c.phase == TunerPhase.locked) {
      final p = (motion.time / 1.1) % 1;
      canvas.drawCircle(
        ArcMeter.centre,
        r * (1 + 0.55 * Curves.easeOut.transform(p)),
        Paint()
          ..color = green.withValues(alpha: 0.7 * (1 - p))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_HoldPainter old) => true;
}
