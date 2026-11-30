import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:record/record.dart';

enum AudioStartResult { started, permissionDenied, failed }

typedef SamplesCallback = void Function(Float64List samples);

/// A stream of mono samples in -1..1 at [sampleRate].
abstract class AudioSource {
  int get sampleRate;
  Future<AudioStartResult> start(SamplesCallback onSamples);
  Future<void> stop();
}

/// The device microphone, as raw 16-bit PCM.
class MicAudioSource implements AudioSource {
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _sub;
  int? _carry; // odd byte left over when a chunk splits a sample

  @override
  int get sampleRate => 44100;

  @override
  Future<AudioStartResult> start(SamplesCallback onSamples) async {
    await stop();
    final recorder = AudioRecorder();
    _recorder = recorder;
    try {
      if (!await recorder.hasPermission()) {
        return AudioStartResult.permissionDenied;
      }
      // Phone voice processing (AGC, noise suppression, echo cancel) mangles
      // sustained instrument notes, so everything is switched off.
      final stream = await recorder.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: sampleRate,
          numChannels: 1,
          autoGain: false,
          echoCancel: false,
          noiseSuppress: false,
        ),
      );
      _carry = null;
      _sub = stream.listen((bytes) => onSamples(_decode(bytes)));
      return AudioStartResult.started;
    } catch (_) {
      await stop();
      return AudioStartResult.failed;
    }
  }

  Float64List _decode(Uint8List bytes) {
    var offset = 0;
    final carry = _carry;
    final total = bytes.length + (carry == null ? 0 : 1);
    final out = Float64List(total ~/ 2);
    var o = 0;
    if (carry != null && bytes.isNotEmpty) {
      out[o++] = _toSample(carry, bytes[0]);
      offset = 1;
    }
    for (; offset + 1 < bytes.length; offset += 2) {
      out[o++] = _toSample(bytes[offset], bytes[offset + 1]);
    }
    _carry = offset < bytes.length ? bytes[offset] : null;
    return out;
  }

  static double _toSample(int lo, int hi) {
    var v = (hi << 8) | lo;
    if (v >= 0x8000) v -= 0x10000;
    return v / 32768.0;
  }

  @override
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    final recorder = _recorder;
    _recorder = null;
    if (recorder != null) {
      try {
        await recorder.stop();
      } catch (_) {}
      await recorder.dispose();
    }
  }
}

/// Synthesised plucks that drift into tune, one string after another.
/// Used for previews and screenshots (`--dart-define=DEMO=true`).
class DemoAudioSource implements AudioSource {
  /// [frequencies] is asked on every pluck, so the demo follows whatever
  /// tuning is selected.
  DemoAudioSource(this.frequencies);

  final List<double> Function() frequencies;
  Timer? _timer;
  double _phase = 0;
  int _elapsed = 0;

  static const _chunk = 2048;
  static const _cycleMs = 4700;

  @override
  int get sampleRate => 44100;

  @override
  Future<AudioStartResult> start(SamplesCallback onSamples) async {
    await stop();
    const stepMs = 46;
    _timer = Timer.periodic(const Duration(milliseconds: stepMs), (_) {
      _elapsed += stepMs;
      final targets = frequencies();
      final index = (_elapsed ~/ _cycleMs) % targets.length;
      final t = (_elapsed % _cycleMs) / _cycleMs;
      final start = index.isEven ? -38.0 : 30.0;
      final cents = t < 0.08 ? start : start * math.exp(-(t - 0.08) * 6.5);
      final gain = t < 0.06 || t > 0.9 ? 0.0 : 0.4;
      final f = targets[index] * math.pow(2, cents / 1200);
      final out = Float64List(_chunk);
      final step = 2 * math.pi * f / sampleRate;
      for (var i = 0; i < _chunk; i++) {
        _phase += step;
        out[i] =
            gain *
            (math.sin(_phase) +
                0.45 * math.sin(2 * _phase) +
                0.2 * math.sin(3 * _phase));
      }
      _phase %= 2 * math.pi;
      onSamples(out);
    });
    return AudioStartResult.started;
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
  }
}
