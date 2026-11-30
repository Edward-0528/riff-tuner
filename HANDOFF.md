# Handoff notes

Context for picking this project up in a new Claude Code session.

## State
- Flutter guitar tuner ("Riff Tuner"), iOS and Android. Bundle ID `com.edward.rifftuner`.
- Three commits on `main`, not yet pushed anywhere.
- `flutter analyze` is clean and `flutter test` passes (24 tests).
- Verified only in a browser demo build (`--dart-define=DEMO=true`). Never run on a
  phone or simulator, and never with a real microphone.

## Design
- The chosen interface is "Arc": dark, one green accent, an arc meter with a
  hold-to-lock ring. Design canvas: https://claude.ai/artifact/RgkEzeXEzoeoNVesJ8yWLU
  (page "Arc — refined").

## Next steps
1. Create an empty GitHub repo (suggested `Edward-0528/riff-tuner`), add it as
   `origin`, push `main`.
2. Run on an iOS simulator and a real device with a guitar; fix what turns up.
3. TestFlight via `.github/workflows/testflight.yml` (untested). It needs an app
   record for the bundle ID in App Store Connect and four repository secrets:
   `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY`, `APPLE_TEAM_ID`.
   With Xcode available locally, `flutter build ipa` plus Xcode's Organizer is
   a simpler first upload.

## Open decisions
- App name "Riff Tuner" is a placeholder.
- The app icon is a first pass.
