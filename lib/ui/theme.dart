import 'package:flutter/widgets.dart';

// Near-black ground, one green for "in tune", one amber for "keep going".
const bg = Color(0xFF0A0B0D);
const bgGlow = Color(0xFF171A21);
const surface = Color(0xFF15171C);
const ink = Color(0xFF0A0B0D);
const text = Color(0xFFF4F5F7);
const dim = Color(0xFF9197A3);
const mute = Color(0xFF5B616B);
const green = Color(0xFF3EE08F);
const amber = Color(0xFFFFB53D);

Color hairline([double alpha = 0.09]) => Color.fromRGBO(255, 255, 255, alpha);
Color glass([double alpha = 0.05]) => Color.fromRGBO(255, 255, 255, alpha);
Color greenTint(double alpha) => Color.fromRGBO(62, 224, 143, alpha);

/// The reference layout is drawn 390 wide and scaled to the device.
const designWidth = 390.0;
const minDesignHeight = 760.0;

TextStyle _variable(
  String family,
  double size,
  int weight,
  Color color,
  double? height,
  double spacing,
) => TextStyle(
  fontFamily: family,
  fontSize: size,
  height: height,
  fontWeight: FontWeight.values[(weight ~/ 100) - 1],
  fontVariations: [FontVariation('wght', weight.toDouble())],
  letterSpacing: spacing,
  color: color,
);

/// Display face: the note, headlines, numerals on keys.
TextStyle display(
  double size, {
  int weight = 700,
  Color color = text,
  double? height = 1,
  double spacing = 0,
}) => _variable('InterTight', size, weight, color, height, spacing);

/// Text face: labels and supporting copy.
TextStyle body(
  double size, {
  int weight = 500,
  Color color = text,
  double? height,
}) => _variable('Inter', size, weight, color, height, 0);

/// Numerals that mustn't jiggle as they change.
TextStyle mono(
  double size, {
  int weight = 500,
  Color color = text,
  double? height = 1,
}) => _variable('JetBrainsMono', size, weight, color, height, 0);
