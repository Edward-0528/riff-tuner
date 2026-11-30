import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../tuner/tuner_controller.dart';
import 'arc_meter.dart';
import 'controls.dart';
import 'meter_motion.dart';
import 'setup_sheet.dart';
import 'theme.dart';

class TunerScreen extends StatefulWidget {
  const TunerScreen({super.key, required this.controller});

  final TunerController controller;

  @override
  State<TunerScreen> createState() => _TunerScreenState();
}

class _TunerScreenState extends State<TunerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _motion = MeterMotion();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _reduceMotion = false;

  TunerController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick)..start();
    _c.start();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _motion.tick(dt, _c, reduceMotion: _reduceMotion);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Never hold the microphone while the app is in the background.
    if (state == AppLifecycleState.resumed) {
      _c.start();
    } else if (state == AppLifecycleState.paused) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.6, -1),
                  radius: 1.1,
                  colors: [bgGlow, bg],
                  stops: [0, 0.62],
                ),
              ),
            ),
          ),
          // A green wash that comes up when a string locks.
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _motion,
                builder: (context, _) => Opacity(
                  opacity: _motion.glow,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0, -0.25),
                        radius: 0.9,
                        colors: [Color(0x333EE08F), Color(0x003EE08F)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                // Lay out at the 390-wide reference size and scale to fit;
                // tall phones get breathing room rather than a stretched design.
                final height = (designWidth * box.maxHeight / box.maxWidth)
                    .clamp(minDesignHeight, 1000.0);
                return Center(
                  child: FittedBox(
                    child: SizedBox(
                      width: designWidth,
                      height: height,
                      // The design is scaled as a whole, so very large system
                      // text sizes are capped rather than breaking the layout.
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.15,
                        child: ListenableBuilder(
                          listenable: _c,
                          builder: (context, _) => _layout(context),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _layout(BuildContext context) {
    final c = _c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: GlassPill(
                  onTap: () => showSetupSheet(context, c),
                  semanticLabel:
                      '${c.instrument.stringCount} string guitar, ${c.tuning.name} tuning. Change instrument or tuning',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        flex: 0,
                        child: Text(
                          c.instrument.label,
                          overflow: TextOverflow.clip,
                          softWrap: false,
                          style: body(15, weight: 600),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Container(
                          width: 3,
                          height: 3,
                          decoration: const BoxDecoration(
                            color: dim,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          c.tuning.name,
                          overflow: TextOverflow.ellipsis,
                          style: body(15, color: dim),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: dim,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: GlassPill(
                  onTap: () => c.auto = !c.auto,
                  semanticLabel: 'Auto-detect string: ${c.auto ? 'on' : 'off'}',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LevelBars(
                        motion: _motion,
                        live: c.micStatus == MicStatus.listening,
                      ),
                      const SizedBox(width: 9),
                      Flexible(
                        child: Text(
                          c.auto ? 'Auto' : 'Manual',
                          overflow: TextOverflow.clip,
                          softWrap: false,
                          style: body(14, weight: 600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Semantics(
                  label: _meterLabel(c),
                  child: ExcludeSemantics(
                    child: ArcMeter(controller: c, motion: _motion),
                  ),
                ),
                const SizedBox(height: 22),
                InstructionCard(
                  controller: c,
                  motion: _motion,
                  onRetryMic: c.start,
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
          StringKeys(controller: c),
        ],
      ),
    );
  }

  String _meterLabel(TunerController c) {
    final note = c.target.label;
    if (!c.active) return '$note, waiting for a note';
    final abs = c.cents.abs().round();
    if (abs <= TunerController.inTuneCents) return '$note, in tune';
    return '$note, $abs cents ${c.cents < 0 ? 'flat' : 'sharp'}';
  }
}
