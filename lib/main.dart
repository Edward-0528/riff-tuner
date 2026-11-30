import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'audio/audio_source.dart';
import 'tuner/tuner_controller.dart';
import 'ui/theme.dart';
import 'ui/tuner_screen.dart';

/// `flutter run --dart-define=DEMO=true` swaps the microphone for synthesised
/// plucks, for previews and screenshots.
const _demo = bool.fromEnvironment('DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: bg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  // You can't tap the screen with both hands on the guitar.
  WakelockPlus.enable().ignore();

  final prefs = await SharedPreferences.getInstance();
  late final TunerController controller;
  controller = TunerController(
    source: _demo
        ? DemoAudioSource(
            () => [
              for (final s in controller.tuning.strings)
                s.frequency(controller.a4),
            ],
          )
        : MicAudioSource(),
    prefs: prefs,
  );
  runApp(RiffTunerApp(controller: controller));
}

class RiffTunerApp extends StatelessWidget {
  const RiffTunerApp({super.key, required this.controller});

  final TunerController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Riff Tuner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(
          primary: green,
          surface: surface,
          onSurface: text,
        ),
      ),
      home: TunerScreen(controller: controller),
    );
  }
}
