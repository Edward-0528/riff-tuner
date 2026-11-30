import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riff_tuner/audio/audio_source.dart';
import 'package:riff_tuner/audio/pitch_detector.dart';
import 'package:riff_tuner/main.dart';
import 'package:riff_tuner/tuner/tuner_controller.dart';
import 'package:riff_tuner/tuner/tuning.dart';

/// A plucked-string-ish tone: fundamental plus strong overtones.
Float64List tone(
  double hz, {
  int samples = 4096,
  double gain = 0.3,
  int rate = 44100,
}) {
  final out = Float64List(samples);
  for (var i = 0; i < samples; i++) {
    final p = 2 * math.pi * hz * i / rate;
    out[i] =
        gain * (math.sin(p) + 0.6 * math.sin(2 * p) + 0.3 * math.sin(3 * p));
  }
  return out;
}

class SilentSource implements AudioSource {
  @override
  int get sampleRate => 44100;
  @override
  Future<AudioStartResult> start(SamplesCallback onSamples) async =>
      AudioStartResult.started;
  @override
  Future<void> stop() async {}
}

Tuning tuningOf(int strings, String id) =>
    instrumentFor(strings).tunings.firstWhere((t) => t.id == id);

/// Loads the app's real typefaces so layout in tests matches a device.
Future<void> loadAppFonts() async {
  for (final family in ['InterTight', 'Inter', 'JetBrainsMono']) {
    final bytes = File('assets/fonts/$family.ttf').readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

void main() {
  setUpAll(loadAppFonts);

  group('YinPitchDetector', () {
    final detector = YinPitchDetector(sampleRate: 44100);

    for (final hz in [
      41.2,
      46.25,
      82.41,
      110.0,
      196.0,
      329.63,
      440.0,
      659.25,
    ]) {
      test('finds $hz Hz within 2 cents', () {
        final result = detector.detect(tone(hz));
        expect(result, isNotNull);
        expect(centsBetween(result!.frequency, hz).abs(), lessThan(2));
        expect(result.clarity, greaterThan(0.9));
      });
    }

    test('rejects noise', () {
      final random = math.Random(7);
      final noise = Float64List.fromList(
        List.generate(4096, (_) => random.nextDouble() * 2 - 1),
      );
      final result = detector.detect(noise);
      expect(result == null || result.clarity < 0.8, isTrue);
    });
  });

  group('Tunings', () {
    test('every tuning has as many strings as its instrument', () {
      for (final instrument in instruments) {
        for (final tuning in instrument.tunings) {
          expect(
            tuning.strings.length,
            instrument.stringCount,
            reason: tuning.id,
          );
        }
      }
    });

    test('ids are unique and resolve', () {
      final ids = [for (final i in instruments) ...i.tunings.map((t) => t.id)];
      expect(ids.toSet().length, ids.length);
      expect(findTuning('8_drop_e').$1.stringCount, 8);
      expect(findTuning('nonsense').$2.id, '6_standard');
    });
  });

  group('TunerController', () {
    TunerController make() =>
        TunerController(source: SilentSource(), haptics: false);

    // 2048 samples is one analysis frame, about 46 ms.
    void play(TunerController c, double hz, {int frames = 12}) =>
        c.addSamples(tone(hz, samples: 2048 * frames));
    void silence(TunerController c) => c.addSamples(Float64List(2048 * 16));

    test('is idle until it hears something', () {
      final c = make();
      c.addSamples(Float64List(4096 * 3));
      expect(c.phase, TunerPhase.idle);
    });

    test('auto-detects the string, asks you to hold, then locks', () {
      final c = make();
      play(c, 110.0, frames: 8);
      expect(c.target.label, 'A2');
      expect(c.cents.abs(), lessThan(1));
      expect(c.phase, TunerPhase.hold);
      expect(c.hold, inExclusiveRange(0, 1));
      expect(c.isTuned(1), isFalse);

      play(c, 110.0, frames: 30);
      expect(c.phase, TunerPhase.locked);
      expect(c.hold, 1);
      expect(c.isTuned(1), isTrue);
      expect(c.tunedCount, 1);
    });

    test('reports flat and sharp with the right size', () {
      final c = make();
      play(c, 82.41 * math.pow(2, -20 / 1200));
      expect(c.target.label, 'E2');
      expect(c.phase, TunerPhase.tuneUp);
      expect(c.cents, closeTo(-20, 1.5));

      play(c, 196.0 * math.pow(2, 15 / 1200));
      expect(c.target.label, 'G3');
      expect(c.phase, TunerPhase.tuneDown);
      expect(c.cents, closeTo(15, 1.5));
    });

    test('a locked string that drifts off loses its tick', () {
      final c = make();
      play(c, 110.0, frames: 40);
      expect(c.isTuned(1), isTrue);
      play(c, 110.0 * math.pow(2, -25 / 1200), frames: 20);
      expect(c.isTuned(1), isFalse);
      expect(c.phase, TunerPhase.tuneUp);
    });

    test('tuning every string reports all tuned', () {
      final c = make();
      for (final s in c.tuning.strings) {
        play(c, s.frequency(440), frames: 40);
        silence(c);
      }
      expect(c.tunedCount, 6);
      expect(c.allTuned, isTrue);
      expect(c.phase, TunerPhase.allTuned);
    });

    test('a hand-picked string stays put and the meter clamps', () {
      final c = make();
      c.selectString(0); // low E
      play(c, 110.0); // playing the A string
      expect(c.auto, isFalse);
      expect(c.target.label, 'E2');
      expect(c.cents, 50);
    });

    test('follows the reference pitch', () {
      final c = make()..a4 = 432;
      play(c, 110.0 * 432 / 440);
      expect(c.cents.abs(), lessThan(1));
    });

    test('goes idle again after the note dies away', () {
      final c = make();
      play(c, 110.0);
      silence(c);
      expect(c.phase, TunerPhase.idle);
    });

    test(
      'changing instrument lands on its standard tuning and clears progress',
      () {
        final c = make();
        play(c, 110.0, frames: 40);
        c.instrument = instrumentFor(7);
        expect(c.tuning.id, '7_standard');
        expect(c.tuning.strings.first.label, 'B1');
        expect(c.tunedCount, 0);
      },
    );

    test('8-string low F# is reachable', () {
      final c = make()..tuning = tuningOf(8, '8_standard');
      play(c, const Pitch(30).frequency(440), frames: 40);
      expect(c.target.label, 'F#1');
      expect(c.phase, TunerPhase.locked);
    });

    test('12-string: unison pairs are tuned one after the other', () {
      final c = make()..tuning = tuningOf(12, '12_standard');
      final b3 = const Pitch(59).frequency(440);
      play(c, b3, frames: 40);
      expect(c.selectedIndex, 8);
      expect(c.isTuned(8), isTrue);
      silence(c);
      play(c, b3, frames: 40);
      expect(
        c.selectedIndex,
        9,
        reason: 'moves on to the second string of the pair',
      );
      expect(c.isTuned(9), isTrue);
    });

    test('12-string: octave pairs are told apart', () {
      final c = make()..tuning = tuningOf(12, '12_standard');
      play(c, const Pitch(40).frequency(440));
      expect(c.selectedIndex, 0);
      silence(c);
      play(c, const Pitch(52).frequency(440));
      expect(c.selectedIndex, 1);
    });
  });

  testWidgets('tuner screen renders, picks strings and opens setup', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final c = TunerController(source: SilentSource(), haptics: false);
    final errors = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.toString());
    addTearDown(() => FlutterError.onError = previous);
    await tester.pumpWidget(RiffTunerApp(controller: c));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Pluck the E2 string'), findsOneWidget);
    expect(find.text('6-string'), findsOneWidget);
    expect(find.text('0 of 6 tuned'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('String 5, A2'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.selectedIndex, 1);
    expect(find.text('Manual'), findsOneWidget);

    await tester.tap(
      find.bySemanticsLabel(RegExp('Change instrument or tuning')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Reference pitch'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('12 string guitar'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.instrument.stringCount, 12);
    await tester.tap(find.bySemanticsLabel('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('0 of 12 tuned'), findsOneWidget);
    expect(errors, isEmpty);

    unawaited(c.stop());
    await tester.pumpWidget(const SizedBox());
  });
}
