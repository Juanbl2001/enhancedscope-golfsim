// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/hole_design.dart';
import '../state/sim_state.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';

/// Opens the FIELD tab's hole-design editor: green distance (slider in the
/// active unit), fairway width (slider, same unit) and bunkers.
/// Changes apply live through [SimState.setHoleDesign] and persist.
Future<void> showHoleDesignSheet(BuildContext context) {
  final colors = context.colors;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: colors.surfaceHigh,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const HoleDesignSheet(),
  );
}

class HoleDesignSheet extends StatelessWidget {
  const HoleDesignSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = SimStateScope.of(context);
    final design = state.holeDesign;
    final meters = state.useMeters;

    // Slider bounds in the CURRENT display unit (60–260 yd equivalent).
    final minD = meters ? Units.yardsToM(60).roundToDouble() : 60.0;
    final maxD = meters ? Units.yardsToM(260).roundToDouble() : 260.0;
    final distanceValue =
        Units.toDisplay(design.greenDistanceYards, meters)
            .roundToDouble()
            .clamp(minD, maxD)
            .toDouble();

    // Fairway width slider, also in the current unit (20–80 yd equivalent).
    final minW = meters
        ? Units.yardsToM(HoleDesign.minFairwayWidthYards).roundToDouble()
        : HoleDesign.minFairwayWidthYards;
    final maxW = meters
        ? Units.yardsToM(HoleDesign.maxFairwayWidthYards).roundToDouble()
        : HoleDesign.maxFairwayWidthYards;
    final widthValue = Units.toDisplay(design.fairwayWidthYards, meters)
        .roundToDouble()
        .clamp(minW, maxW)
        .toDouble();

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('HOLE DESIGN', style: AppType.section(colors)),
            const SizedBox(height: 10),
            _Panel(
              label: 'GREEN DISTANCE',
              value: '${distanceValue.round()} ${Units.unitLabel(meters)}',
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: colors.accent,
                  inactiveTrackColor: colors.stroke,
                  thumbColor: colors.accent,
                  overlayColor: colors.accent.withValues(alpha: 0.15),
                  trackHeight: 3,
                ),
                child: Slider(
                  min: minD,
                  max: maxD,
                  divisions: (maxD - minD).round(),
                  value: distanceValue,
                  onChanged: (v) => state.setHoleDesign(design.copyWith(
                    greenDistanceYards:
                        meters ? Units.mToYards(v) : v,
                  )),
                ),
              ),
            ),
            _Panel(
              label: 'FAIRWAY WIDTH',
              value: '${widthValue.round()} ${Units.unitLabel(meters)}',
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: colors.accent,
                  inactiveTrackColor: colors.stroke,
                  thumbColor: colors.accent,
                  overlayColor: colors.accent.withValues(alpha: 0.15),
                  trackHeight: 3,
                ),
                child: Slider(
                  min: minW,
                  max: maxW,
                  divisions: (maxW - minW).round(),
                  value: widthValue,
                  onChanged: (v) => state.setHoleDesign(design.copyWith(
                    fairwayWidthYards: meters ? Units.mToYards(v) : v,
                  )),
                ),
              ),
            ),
            _Panel(
              label: 'BUNKERS',
              child: _Segments<Bunkers>(
                options: Bunkers.values,
                selected: design.bunkers,
                labelOf: (b) => switch (b) {
                  Bunkers.none => 'None',
                  Bunkers.left => 'Left',
                  Bunkers.right => 'Right',
                  Bunkers.both => 'Both',
                },
                onSelect: (b) =>
                    state.setHoleDesign(design.copyWith(bunkers: b)),
              ),
            ),
            TextButton(
              onPressed: () => state.setHoleDesign(HoleDesign.defaults),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 10),
                minimumSize: const Size(0, 36),
              ),
              child: Text(
                'RESET TO DEFAULT',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: colors.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One dark setting panel: section label (optional live value on the right)
/// plus the control below it.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.label,
    required this.child,
    this.value,
  });

  final String label;
  final String? value;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: AppType.section(colors))),
              if (value != null)
                Text(
                  value!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: colors.accent,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

/// Segmented control styled like the field tab's chips: selected segment
/// gets the olive accent, the rest stay quiet.
class _Segments<T> extends StatelessWidget {
  const _Segments({
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelect,
  });

  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _Segment(
              label: labelOf(options[i]),
              selected: options[i] == selected,
              onTap: () => onSelect(options[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: selected ? colors.accentDim : colors.surfaceHigh,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? colors.accent : colors.stroke,
            ),
          ),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? colors.accent : colors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
