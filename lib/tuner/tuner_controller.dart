import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/audio_source.dart';
import '../audio/pitch_detector.dart';
import 'tuning.dart';

enum MicStatus { stopped, listening, denied, error }

/// What the screen should be telling the player right now.
enum TunerPhase { micBlocked, idle, tuneUp, tuneDown, hold, locked, allTuned }

/// Turns microphone samples into "which string, how far off, and is it done".
class TunerController extends ChangeNotifier {
  TunerController({required this.source, this.prefs, this.haptics = true})
    : _detector = YinPitchDetector(
        sampleRate: source.sampleRate,
        windowSize: _window,
      ),
      _holdFramesNeeded = (holdSeconds * source.sampleRate / _hop).round() {
    final p = prefs;
    if (p != null) {
      final (instrument, tuning) = findTuning(p.getString('tuning'));
      _instrument = instrument;
      _tuning = tuning;
      _a4 = (p.getDouble('a4') ?? 440).clamp(minA4, maxA4);
      _auto = p.getBool('auto') ?? true;
    }
  }

  static const _window = 4096;
  static const _hop = 2048;
  static const double minA4 = 430;
  static const double maxA4 = 450;

  /// Within this many cents counts as in tune.
  static const double inTuneCents = 3;

  /// How long a string has to stay in tune before it locks.
  static const double holdSeconds = 1.0;

  final AudioSource source;
  final SharedPreferences? prefs;
  final bool haptics;
  final YinPitchDetector _detector;
  final int _holdFramesNeeded;

  final Float64List _buffer = Float64List(_window);
  int _fill = 0;

  Instrument _instrument = instruments.first;
  Tuning _tuning = instruments.first.tunings.first;
  double _a4 = 440;
  bool _auto = true;
  int _selected = 0;
  MicStatus _mic = MicStatus.stopped;

  final List<double> _recent = [];
  final Set<int> _tuned = {};
  int _jumps = 0;
  int _switchVotes = 0;
  int _silentFrames = 0;
  int _holdFrames = 0;
  bool _active = false;
  bool _locked = false;
  double _cents = 0;
  double _frequency = 0;
  double _level = 0;

  // --- Settings -----------------------------------------------------------

  Instrument get instrument => _instrument;
  Tuning get tuning => _tuning;
  double get a4 => _a4;
  bool get auto => _auto;
  int get selectedIndex => _selected;
  MicStatus get micStatus => _mic;

  /// Switches instrument, landing on its first (standard) tuning.
  set instrument(Instrument value) {
    if (value == _instrument) return;
    _instrument = value;
    tuning = value.tunings.first;
  }

  set tuning(Tuning value) {
    _tuning = value;
    _selected = 0;
    _tuned.clear();
    _resetReading();
    prefs?.setString('tuning', value.id);
    notifyListeners();
  }

  set a4(double value) {
    _a4 = value.clamp(minA4, maxA4);
    _tuned.clear();
    prefs?.setDouble('a4', _a4);
    notifyListeners();
  }

  set auto(bool value) {
    _auto = value;
    prefs?.setBool('auto', value);
    notifyListeners();
  }

  /// Picking a string by hand pins the tuner to it (auto-detect off).
  void selectString(int index) {
    _selected = index;
    _auto = false;
    prefs?.setBool('auto', false);
    _resetReading();
    notifyListeners();
  }

  // --- Reading ------------------------------------------------------------

  Pitch get target => _tuning.strings[_selected];
  double get targetFrequency => target.frequency(_a4);

  /// True while a note is ringing.
  bool get active => _active;

  /// Smoothed offset from the target, clamped to the meter's ±50 range.
  double get cents => _cents.clamp(-50.0, 50.0);
  double get frequency => _frequency;

  /// Input loudness, 0..1, for the listening indicator.
  double get level => _level;

  /// 0..1: how far through the hold the current string is.
  double get hold =>
      _locked ? 1 : (_holdFrames / _holdFramesNeeded).clamp(0.0, 1.0);

  /// The current string has been held in tune long enough.
  bool get locked => _locked;

  bool isTuned(int index) => _tuned.contains(index);
  int get tunedCount => _tuned.length;
  bool get allTuned => _tuned.length == _tuning.strings.length;

  TunerPhase get phase {
    if (_mic == MicStatus.denied || _mic == MicStatus.error) {
      return TunerPhase.micBlocked;
    }
    if (!_active) return allTuned ? TunerPhase.allTuned : TunerPhase.idle;
    if (_locked) return TunerPhase.locked;
    if (_cents.abs() <= inTuneCents) return TunerPhase.hold;
    return _cents < 0 ? TunerPhase.tuneUp : TunerPhase.tuneDown;
  }

  // --- Audio --------------------------------------------------------------

  Future<void> start() async {
    if (_mic == MicStatus.listening) return;
    final result = await source.start(addSamples);
    _mic = switch (result) {
      AudioStartResult.started => MicStatus.listening,
      AudioStartResult.permissionDenied => MicStatus.denied,
      AudioStartResult.failed => MicStatus.error,
    };
    notifyListeners();
  }

  Future<void> stop() async {
    await source.stop();
    _mic = MicStatus.stopped;
    _fill = 0;
    _level = 0;
    _resetReading();
    notifyListeners();
  }

  /// Feeds mono samples (-1..1) into the analyser. Public so tests and demo
  /// sources can drive the tuner without a microphone.
  void addSamples(Float64List samples) {
    for (var i = 0; i < samples.length; i++) {
      _buffer[_fill++] = samples[i];
      if (_fill == _window) {
        _analyse();
        _buffer.setRange(0, _window - _hop, _buffer, _hop);
        _fill = _window - _hop;
      }
    }
  }

  void _analyse() {
    var energy = 0.0;
    for (var i = 0; i < _window; i++) {
      energy += _buffer[i] * _buffer[i];
    }
    final rms = math.sqrt(energy / _window);
    final level = (rms * 6).clamp(0.0, 1.0);
    _level += (level - _level) * 0.5;
    if (rms < 0.005) return _onSilence();

    final result = _detector.detect(_buffer);
    if (result == null || result.clarity < 0.8) return _onSilence();
    _onPitch(result.frequency);
  }

  void _onSilence() {
    _silentFrames++;
    if (_silentFrames > 10 && _active) {
      _active = false;
      _locked = false;
      _holdFrames = 0;
      _recent.clear();
    }
    notifyListeners();
  }

  void _onPitch(double f) {
    _silentFrames = 0;

    // A single wild frame (pick attack, octave slip) is dropped; two in a row
    // means the player really moved to another note.
    if (_recent.isNotEmpty && centsBetween(f, _median()).abs() > 80) {
      if (++_jumps < 2) return;
      _recent.clear();
    }
    _jumps = 0;
    _recent.add(f);
    if (_recent.length > 5) _recent.removeAt(0);
    final freq = _median();

    var fresh = !_active;
    if (_auto) {
      final nearest = _nearestString(freq);
      if (nearest != _selected) {
        if (++_switchVotes >= 2 || !_active) {
          _selected = nearest;
          _switchVotes = 0;
          fresh = true;
        }
      } else {
        _switchVotes = 0;
      }
    }

    final raw = centsBetween(freq, targetFrequency);
    if (fresh) {
      _cents = raw;
      _holdFrames = 0;
      _locked = false;
    } else {
      _cents += 0.4 * (raw - _cents);
    }
    _frequency = freq;
    _active = true;

    final off = _cents.abs();
    if (off <= inTuneCents) {
      if (!_locked && ++_holdFrames >= _holdFramesNeeded) {
        _locked = true;
        _tuned.add(_selected);
        if (haptics) {
          allTuned
              ? HapticFeedback.heavyImpact()
              : HapticFeedback.mediumImpact();
        }
      }
    } else if (off > inTuneCents + 2) {
      // Drifted out again: start the hold over, and if it had been ticked
      // off earlier it no longer is.
      _holdFrames = 0;
      _locked = false;
      if (off > 8) _tuned.remove(_selected);
    }
    notifyListeners();
  }

  double _median() {
    final sorted = [..._recent]..sort();
    return sorted[sorted.length ~/ 2];
  }

  int _nearestString(double f) {
    var best = 0;
    var bestDistance = double.infinity;
    final strings = _tuning.strings;
    for (var i = 0; i < strings.length; i++) {
      final distance = centsBetween(f, strings[i].frequency(_a4)).abs();
      if (distance < bestDistance - 0.001) {
        bestDistance = distance;
        best = i;
      }
    }
    // A 12-string has pairs at the same pitch. Stay on the one being tuned;
    // once it is done and the next pluck comes, move to its partner.
    final midi = strings[best].midi;
    final samePitch = strings[_selected].midi == midi;
    if (samePitch && (_active || !_tuned.contains(_selected))) return _selected;
    for (var i = 0; i < strings.length; i++) {
      if (strings[i].midi == midi && !_tuned.contains(i)) return i;
    }
    return strings[_selected].midi == midi ? _selected : best;
  }

  void _resetReading() {
    _recent.clear();
    _jumps = 0;
    _switchVotes = 0;
    _holdFrames = 0;
    _locked = false;
    _active = false;
    _cents = 0;
  }

  @override
  void dispose() {
    source.stop();
    super.dispose();
  }
}
