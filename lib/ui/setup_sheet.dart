import 'package:material_ui/material_ui.dart';

import '../tuner/tuner_controller.dart';
import '../tuner/tuning.dart';
import 'theme.dart';

/// Bottom sheet for choosing the instrument, its tuning and the reference pitch.
Future<void> showSetupSheet(BuildContext context, TunerController controller) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: surface,
    barrierColor: const Color(0x8C000000),
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      side: BorderSide(color: hairline(0.1)),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (context) => _SetupSheet(controller: controller),
  );
}

class _SetupSheet extends StatelessWidget {
  const _SetupSheet({required this.controller});

  final TunerController controller;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final c = controller;
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: hairline(0.2),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Instrument', style: display(22, spacing: -0.3)),
                      _Tap(
                        label: 'Done',
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: text,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Text(
                            'Done',
                            style: body(14, weight: 600, color: ink),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        for (final instrument in instruments)
                          Expanded(
                            child: _Tap(
                              label: '${instrument.stringCount} string guitar',
                              selected: instrument == c.instrument,
                              onTap: () => c.instrument = instrument,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                height: 52,
                                decoration: BoxDecoration(
                                  color: instrument == c.instrument
                                      ? text
                                      : const Color(0x00000000),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${instrument.stringCount}',
                                      style: display(
                                        20,
                                        weight: 800,
                                        color: instrument == c.instrument
                                            ? ink
                                            : dim,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'string',
                                      style: body(
                                        10.5,
                                        color: instrument == c.instrument
                                            ? ink
                                            : dim,
                                        height: 1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Tuning', style: body(13, color: dim)),
                  const SizedBox(height: 10),
                  Flexible(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: ColoredBox(
                        color: bg,
                        child: ListView(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          children: [
                            for (final tuning in c.instrument.tunings)
                              _TuningRow(
                                tuning: tuning,
                                selected: tuning.id == c.tuning.id,
                                onTap: () => c.tuning = tuning,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    height: 54,
                    padding: const EdgeInsets.only(left: 16, right: 6),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Reference pitch',
                            style: body(15.5, weight: 600),
                          ),
                        ),
                        _Stepper(
                          icon: Icons.remove_rounded,
                          label: 'Lower reference pitch',
                          onTap: () => c.a4 = c.a4 - 1,
                        ),
                        SizedBox(
                          width: 96,
                          child: Center(
                            child: Text(
                              'A4 = ${c.a4.round()}',
                              style: mono(14, weight: 700),
                            ),
                          ),
                        ),
                        _Stepper(
                          icon: Icons.add_rounded,
                          label: 'Raise reference pitch',
                          onTap: () => c.a4 = c.a4 + 1,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TuningRow extends StatelessWidget {
  const _TuningRow({
    required this.tuning,
    required this.selected,
    required this.onTap,
  });

  final Tuning tuning;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final paired = tuning.strings.length > 8;
    return _Tap(
      label: '${tuning.name} tuning, ${tuning.notes}',
      selected: selected,
      onTap: onTap,
      child: Container(
        height: 54,
        padding: const EdgeInsets.only(left: 16, right: 14),
        decoration: BoxDecoration(
          color: selected ? glass() : const Color(0x00000000),
          border: Border(bottom: BorderSide(color: hairline(0.06))),
        ),
        child: Row(
          children: [
            Expanded(child: Text(tuning.name, style: body(15.5, weight: 600))),
            Text(
              paired ? 'paired courses' : tuning.notes,
              style: mono(12, color: dim),
            ),
            const SizedBox(width: 12),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? green : const Color(0x00000000),
                border: Border.all(
                  color: selected ? green : hairline(0.25),
                  width: 2,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check_rounded, color: ink, size: 14)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Tap(
      label: label,
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: glass(0.07),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: text, size: 20),
      ),
    );
  }
}

class _Tap extends StatelessWidget {
  const _Tap({
    required this.label,
    required this.onTap,
    required this.child,
    this.selected,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }
}
