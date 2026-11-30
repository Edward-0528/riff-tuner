import 'dart:typed_data';

class PitchResult {
  const PitchResult(this.frequency, this.clarity);

  /// Fundamental frequency in Hz.
  final double frequency;

  /// 0..1, how periodic the signal was (1 = perfectly periodic).
  final double clarity;
}

/// YIN fundamental-frequency estimator (de Cheveigné & Kawahara, 2002).
///
/// Works on a window of mono samples in -1..1. The window must hold at least
/// two periods of the lowest note you care about: 4096 samples at 44.1 kHz
/// reaches down to ~40 Hz, enough for an 8-string guitar's low F#1 (46 Hz)
/// and a 4-string bass's low E1 (41 Hz).
class YinPitchDetector {
  YinPitchDetector({
    required this.sampleRate,
    this.windowSize = 4096,
    this.threshold = 0.15,
    double minFrequency = 40,
    double maxFrequency = 1400,
  }) : _half = windowSize ~/ 2,
       _tauMin = (sampleRate / maxFrequency).floor().clamp(
         2,
         windowSize ~/ 2 - 2,
       ),
       _tauMax = (sampleRate / minFrequency).ceil().clamp(
         4,
         windowSize ~/ 2 - 1,
       ),
       _d = Float64List(windowSize ~/ 2 + 1);

  final int sampleRate;
  final int windowSize;
  final double threshold;
  final int _half;
  final int _tauMin;
  final int _tauMax;
  final Float64List _d;

  PitchResult? detect(Float64List x) {
    assert(x.length >= windowSize);
    final d = _d;

    // Difference function, then cumulative-mean-normalise it in place.
    d[0] = 1;
    var running = 0.0;
    for (var tau = 1; tau <= _tauMax; tau++) {
      var sum = 0.0;
      for (var j = 0; j < _half; j++) {
        final diff = x[j] - x[j + tau];
        sum += diff * diff;
      }
      running += sum;
      d[tau] = running == 0 ? 1 : sum * tau / running;
    }

    // First dip under the threshold, walked down to its local minimum.
    var best = -1;
    for (var tau = _tauMin; tau < _tauMax; tau++) {
      if (d[tau] < threshold) {
        while (tau + 1 < _tauMax && d[tau + 1] < d[tau]) {
          tau++;
        }
        best = tau;
        break;
      }
    }
    if (best == -1) {
      // Nothing confidently periodic: fall back to the global minimum.
      var min = double.infinity;
      for (var tau = _tauMin; tau < _tauMax; tau++) {
        if (d[tau] < min) {
          min = d[tau];
          best = tau;
        }
      }
      if (best == -1 || min > 0.4) return null;
    }

    // Parabolic interpolation for sub-sample period accuracy.
    var period = best.toDouble();
    if (best > 1 && best < _tauMax - 1) {
      final a = d[best - 1], b = d[best], c = d[best + 1];
      final denom = a - 2 * b + c;
      if (denom.abs() > 1e-12) period += (a - c) / (2 * denom);
    }
    return PitchResult(sampleRate / period, (1 - d[best]).clamp(0.0, 1.0));
  }
}
