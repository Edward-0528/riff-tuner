import 'dart:math' as math;

// ASCII accidentals on purpose: they read clearly at small sizes in every font.
const _noteNames = [
  'C',
  'C#',
  'D',
  'Eb',
  'E',
  'F',
  'F#',
  'G',
  'Ab',
  'A',
  'Bb',
  'B',
];

/// A pitch identified by MIDI note number (A4 = 69).
class Pitch {
  const Pitch(this.midi);
  final int midi;

  String get name => _noteNames[midi % 12];
  int get octave => midi ~/ 12 - 1;
  String get label => '$name$octave';

  double frequency(double a4) => a4 * math.pow(2, (midi - 69) / 12).toDouble();
}

/// Signed distance from [target] to [frequency] in cents (100 per semitone).
double centsBetween(double frequency, double target) =>
    1200 * math.log(frequency / target) / math.ln2;

class Tuning {
  const Tuning(this.id, this.name, this.strings);

  /// Stable key used when saving the user's choice.
  final String id;
  final String name;

  /// In the order the strings sit on the neck, lowest course first. On a
  /// 12-string each course is two neighbouring entries.
  final List<Pitch> strings;

  String get notes => strings.map((s) => s.name).join(' ');
}

class Instrument {
  const Instrument(this.stringCount, this.tunings);
  final int stringCount;
  final List<Tuning> tunings;

  String get label => '$stringCount-string';
}

List<Pitch> _p(List<int> midi) => [for (final m in midi) Pitch(m)];

final List<Instrument> instruments = [
  Instrument(6, [
    Tuning('6_standard', 'Standard', _p([40, 45, 50, 55, 59, 64])),
    Tuning('6_drop_d', 'Drop D', _p([38, 45, 50, 55, 59, 64])),
    Tuning('6_drop_c', 'Drop C', _p([36, 43, 48, 53, 57, 62])),
    Tuning('6_half_down', 'Half step down', _p([39, 44, 49, 54, 58, 63])),
    Tuning('6_full_down', 'Whole step down', _p([38, 43, 48, 53, 57, 62])),
    Tuning('6_dadgad', 'DADGAD', _p([38, 45, 50, 55, 57, 62])),
    Tuning('6_open_g', 'Open G', _p([38, 43, 50, 55, 59, 62])),
    Tuning('6_open_d', 'Open D', _p([38, 45, 50, 54, 57, 62])),
  ]),
  Instrument(7, [
    Tuning('7_standard', 'Standard', _p([35, 40, 45, 50, 55, 59, 64])),
    Tuning('7_drop_a', 'Drop A', _p([33, 40, 45, 50, 55, 59, 64])),
    Tuning('7_half_down', 'Half step down', _p([34, 39, 44, 49, 54, 58, 63])),
  ]),
  Instrument(8, [
    Tuning('8_standard', 'Standard', _p([30, 35, 40, 45, 50, 55, 59, 64])),
    Tuning('8_drop_e', 'Drop E', _p([28, 35, 40, 45, 50, 55, 59, 64])),
    Tuning(
      '8_half_down',
      'Half step down',
      _p([29, 34, 39, 44, 49, 54, 58, 63]),
    ),
  ]),
  Instrument(12, [
    // The four low courses pair each string with one an octave up; the top
    // two courses are unison pairs.
    Tuning(
      '12_standard',
      'Standard',
      _p([40, 52, 45, 57, 50, 62, 55, 67, 59, 59, 64, 64]),
    ),
    Tuning(
      '12_drop_d',
      'Drop D',
      _p([38, 50, 45, 57, 50, 62, 55, 67, 59, 59, 64, 64]),
    ),
    Tuning(
      '12_half_down',
      'Half step down',
      _p([39, 51, 44, 56, 49, 61, 54, 66, 58, 58, 63, 63]),
    ),
  ]),
];

Instrument instrumentFor(int stringCount) => instruments.firstWhere(
  (i) => i.stringCount == stringCount,
  orElse: () => instruments.first,
);

/// Finds a saved tuning by id, falling back to 6-string standard.
(Instrument, Tuning) findTuning(String? id) {
  for (final instrument in instruments) {
    for (final tuning in instrument.tunings) {
      if (tuning.id == id) return (instrument, tuning);
    }
  }
  return (instruments.first, instruments.first.tunings.first);
}
