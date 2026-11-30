# Riff Tuner

A guitar tuner for iOS and Android, built with Flutter. Supports 6-, 7-, 8- and 12-string guitars with alternate tunings.

## Run it

```bash
flutter pub get
flutter run
```

To see the interface without a guitar, run with synthesised plucks instead of the microphone:

```bash
flutter run --dart-define=DEMO=true
```

## Test

```bash
flutter test
```

## How it is laid out

- `lib/audio/` — microphone capture and the YIN pitch detector.
- `lib/tuner/` — instruments and tunings, and the controller that turns pitch readings into "which string, how far off, is it locked".
- `lib/ui/` — the Arc screen: meter painter, instruction card, string keys and the setup sheet.

Fonts (Inter, Inter Tight, JetBrains Mono) are bundled under the SIL Open Font License; see `assets/fonts/OFL.txt`.
