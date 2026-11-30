import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tuner/tuner_controller.dart';
import '../tuner/tuning.dart';
import 'meter_motion.dart';
import 'theme.dart';

/// A rounded glass pill used for the two top-bar controls.
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.onTap,
    required this.semanticLabel,
    required this.child,
  });

  final VoidCallback onTap;
  final String semanticLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            color: glass(),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: hairline()),
          ),
          child: Center(widthFactor: 1, child: child),
        ),
      ),
    );
  }
}

/// Five bars that move with the incoming sound, so you can see it hears you.
class LevelBars extends StatelessWidget {
  const LevelBars({super.key, required this.motion, required this.live});

  final MeterMotion motion;
  final bool live;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(25, 18),
    painter: _BarsPainter(motion, live),
  );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.motion, this.live) : super(repaint: motion);

  final MeterMotion motion;
  final bool live;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = live && motion.level > 0.03 ? green : dim;
    for (var i = 0; i < 5; i++) {
      final wobble =
          (math.sin(motion.time * 11 + i * 1.7) * math.cos(motion.time * 7 + i))
              .abs();
      final h = 4 + 14 * motion.level * (0.35 + 0.65 * wobble);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(1.5 + i * 5.5, size.height / 2),
            width: 3,
            height: h,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.live != live;
}

/// The one line of instruction under the meter.
class InstructionCard extends StatelessWidget {
  const InstructionCard({
    super.key,
    required this.controller,
    required this.motion,
    required this.onRetryMic,
  });

  final TunerController controller;
  final MeterMotion motion;
  final VoidCallback onRetryMic;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final phase = c.phase;
    final target = c.target.label;
    final (headline, subline) = switch (phase) {
      TunerPhase.micBlocked =>
        c.micStatus == MicStatus.denied
            ? ('Microphone is off', 'Allow access in Settings, then tap here')
            : ("Can't reach the microphone", 'Tap to try again'),
      TunerPhase.allTuned => (
        'All ${c.tuning.strings.length} strings in tune',
        'Ready to play',
      ),
      TunerPhase.idle => (
        'Pluck the $target string',
        'Let the open string ring',
      ),
      TunerPhase.locked => ('In tune', '$target is locked'),
      TunerPhase.hold => ('Hold it there', 'Keep the note ringing'),
      TunerPhase.tuneUp => ('Tune up', 'Tighten the string'),
      TunerPhase.tuneDown => ('Tune down', 'Loosen the string'),
    };
    final good = phase == TunerPhase.locked || phase == TunerPhase.allTuned;
    final badge = switch (phase) {
      TunerPhase.tuneUp ||
      TunerPhase.tuneDown ||
      TunerPhase.micBlocked => amber,
      TunerPhase.idle => mute,
      _ => green,
    };

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: 68,
      padding: const EdgeInsets.only(left: 10, right: 22),
      decoration: BoxDecoration(
        color: good ? greenTint(0.1) : glass(0.045),
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: good ? greenTint(0.35) : hairline()),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: badge, shape: BoxShape.circle),
            child: _BadgeIcon(phase: phase, motion: motion),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    headline,
                    style: display(24, height: 1.05, spacing: -0.3),
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    subline,
                    style: body(13.5, weight: 400, color: dim),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Semantics(
      liveRegion: true,
      button: phase == TunerPhase.micBlocked,
      label: '$headline. $subline',
      excludeSemantics: true,
      child: phase == TunerPhase.micBlocked
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRetryMic,
              child: card,
            )
          : card,
    );
  }
}

class _BadgeIcon extends StatelessWidget {
  const _BadgeIcon({required this.phase, required this.motion});

  final TunerPhase phase;
  final MeterMotion motion;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case TunerPhase.tuneUp:
      case TunerPhase.tuneDown:
        // The chevron keeps travelling in the direction to tune.
        final up = phase == TunerPhase.tuneUp;
        return AnimatedBuilder(
          animation: motion,
          builder: (context, child) {
            final p = (motion.time / 0.85) % 1;
            final travel =
                (5 - 10 * Curves.easeOut.transform(p)) * (up ? 1 : -1);
            final opacity = p < 0.45 ? p / 0.45 : 1 - (p - 0.45) / 0.55;
            return Opacity(
              opacity: opacity.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, travel),
                child: child,
              ),
            );
          },
          child: Icon(
            up
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            color: ink,
            size: 34,
          ),
        );
      case TunerPhase.locked:
      case TunerPhase.allTuned:
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.4, end: 1),
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: const Icon(Icons.check_rounded, color: ink, size: 28),
        );
      case TunerPhase.micBlocked:
        return const Icon(Icons.mic_off_rounded, color: ink, size: 24);
      case TunerPhase.idle:
      case TunerPhase.hold:
        return AnimatedBuilder(
          animation: motion,
          builder: (context, child) => Opacity(
            opacity:
                0.35 + 0.65 * (0.5 + 0.5 * math.sin(motion.time * 2 * math.pi)),
            child: child,
          ),
          child: Center(
            child: Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(
                color: ink,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
    }
  }
}

/// The row (or two) of string keys along the bottom.
class StringKeys extends StatelessWidget {
  const StringKeys({super.key, required this.controller});

  final TunerController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final strings = c.tuning.strings;
    final n = strings.length;
    final cols = n > 6 ? (n / 2).ceil() : n;
    final lo = strings.map((s) => s.midi).reduce(math.min);
    final hi = strings.map((s) => s.midi).reduce(math.max);

    Widget key(int i) {
      final p = strings[i];
      // The bar under each note is as thick as the string is heavy.
      final gauge = 1.5 + (hi - p.midi) / math.max(1, hi - lo) * 3;
      return Expanded(
        child: _StringKey(
          pitch: p,
          number: n - i,
          gauge: gauge,
          current: i == c.selectedIndex && c.phase != TunerPhase.allTuned,
          tuned: c.isTuned(i),
          onTap: () => c.selectString(i),
        ),
      );
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Strings', style: body(13, color: dim)),
            Row(
              children: [
                Text(
                  '${c.tunedCount} of $n tuned',
                  style: body(13, color: dim),
                ),
                const SizedBox(width: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SizedBox(
                    width: 56,
                    height: 4,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ColoredBox(color: hairline(0.1)),
                        ),
                        AnimatedFractionallySizedBox(
                          duration: const Duration(milliseconds: 400),
                          curve: Curves.easeOut,
                          widthFactor: c.tunedCount / n,
                          heightFactor: 1,
                          alignment: Alignment.centerLeft,
                          child: const ColoredBox(color: green),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (var row = 0; row * cols < n; row++) ...[
          if (row > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (var k = 0; k < cols; k++) ...[
                if (k > 0) const SizedBox(width: 8),
                if (row * cols + k < n)
                  key(row * cols + k)
                else
                  const Expanded(child: SizedBox()),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _StringKey extends StatelessWidget {
  const _StringKey({
    required this.pitch,
    required this.number,
    required this.gauge,
    required this.current,
    required this.tuned,
    required this.onTap,
  });

  final Pitch pitch;
  final int number;
  final double gauge;
  final bool current;
  final bool tuned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = current ? ink : (tuned ? green : text);
    return Semantics(
      button: true,
      selected: current,
      label: 'String $number, ${pitch.label}${tuned ? ', in tune' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: double.infinity,
              height: 62,
              decoration: BoxDecoration(
                color: current ? text : (tuned ? greenTint(0.1) : glass()),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: current
                      ? text
                      : (tuned ? greenTint(0.35) : hairline()),
                ),
                boxShadow: [
                  if (current)
                    const BoxShadow(
                      color: Color(0x73000000),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(pitch.name, style: display(18, color: fg)),
                        Padding(
                          padding: const EdgeInsets.only(left: 1.5),
                          child: Text(
                            '${pitch.octave}',
                            style: display(
                              11,
                              weight: 600,
                              color: fg.withValues(alpha: 0.7),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 7),
                  Container(
                    width: 22,
                    height: gauge,
                    decoration: BoxDecoration(
                      color: fg.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: -4,
              top: -5,
              child: AnimatedScale(
                scale: tuned ? 1 : 0,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: green,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: bg,
                      width: 3,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    ),
                  ),
                  child: const Icon(Icons.check_rounded, color: ink, size: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
