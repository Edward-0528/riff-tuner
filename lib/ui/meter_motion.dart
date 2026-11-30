import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../tuner/tuner_controller.dart';

/// Per-frame animation state for the meter. The tuner reports about twenty
/// readings a second; this eases between them so the bead glides.
class MeterMotion extends ChangeNotifier {
  double time = 0;

  /// Where the bead is drawn, in cents.
  double cents = 0;

  /// Two lagging copies of [cents] that draw the bead's trail.
  double trail1 = 0;
  double trail2 = 0;

  /// Eased copies of the controller's hold progress and input level.
  double hold = 0;
  double level = 0;

  /// 0..1, fades the green wash in and out.
  double glow = 0;

  void tick(double dt, TunerController c, {required bool reduceMotion}) {
    dt = math.min(dt, 0.05);
    time += dt;
    final target = c.active ? c.cents : 0.0;
    final good = c.phase == TunerPhase.locked || c.phase == TunerPhase.allTuned;
    if (reduceMotion) {
      cents = trail1 = trail2 = target;
      hold = c.hold;
      level = c.level;
      glow = good ? 1 : 0;
    } else {
      cents += (target - cents) * math.min(1, dt * 11);
      trail1 += (cents - trail1) * math.min(1, dt * 7);
      trail2 += (cents - trail2) * math.min(1, dt * 4);
      hold += (c.hold - hold) * math.min(1, dt * (c.hold < hold ? 14 : 9));
      level += (c.level - level) * math.min(1, dt * 12);
      glow += ((good ? 1 : 0) - glow) * math.min(1, dt * 4);
    }
    notifyListeners();
  }

  bool get moving => (trail2 - cents).abs() > 1.2;
}

/// Maps cents to a position along the arc, -1..1. The scale is stretched near
/// the middle so the last few cents are easy to see.
double meterScale(double cents) =>
    cents.sign * math.pow(math.min(50, cents.abs()) / 50, 0.6).toDouble();
