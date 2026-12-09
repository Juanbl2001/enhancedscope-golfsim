// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/shot.dart';
import '../shot_source/shot_source.dart';
import '../state/sim_state.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';
import '../widgets/club_selector.dart';
import '../widgets/metric_tile.dart';
import '../widgets/shot_table.dart';

/// Dark, Trackman-inspired practice dashboard: club selector, metric tiles,
/// HIT SHOT button, session shot table for the selected club.
class RangeScreen extends StatelessWidget {
  const RangeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SimStateScope.of(context);
    final shots = state.selectedClubShots;
    final connected = state.connection == LmConnectionState.connected;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const ClubSelector(),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionTitle('${state.selectedClub.label} · Session'),
              _MetricGrid(shots: shots, useMeters: state.useMeters),
              const SizedBox(height: 16),
              _HitShotButton(connected: connected),
              const SizedBox(height: 12),
              _SessionTable(shots: shots),
              if (state.shots.isNotEmpty) ...[
                const SizedBox(height: 8),
                const _EndSessionButton(),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        text.toUpperCase(),
        style: AppType.section(colors),
      ),
    );
  }
}

/// 2 rows x 3 columns of metric tiles for the selected club's session.
class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.shots, required this.useMeters});

  final List<Shot> shots;

  /// Distances convert to meters when the user picked meters; apex converts
  /// feet → meters. Speeds stay mph.
  final bool useMeters;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = (constraints.maxWidth - _gap * 2) / 3;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: _tiles(colors)
              .map((t) => SizedBox(
                    width: tileWidth,
                    height: 92,
                    child: t,
                  ))
              .toList(),
        );
      },
    );
  }

  List<Widget> _tiles(AppPalette colors) {
    final last = shots.isEmpty ? null : shots.first;
    final prev = shots.length < 2 ? null : shots[1];
    double apexOf(Shot s) => s.modeledApexFeet ?? 0;

    String average(double Function(Shot) pick, {bool distance = false}) {
      if (shots.isEmpty) return '';
      final sum = shots.map(pick).reduce((a, b) => a + b);
      final avg = sum / shots.length;
      if (!distance) return metric0(avg);
      return Units.value(avg, useMeters);
    }

    /// Delta of the last shot vs the one before it; null when < 2 shots.
    (String, Color)? delta(double Function(Shot) pick,
        {bool distance = false}) {
      if (last == null || prev == null) return null;
      final d = pick(last) - pick(prev);
      if (distance) {
        final dm = Units.toDisplay(d, useMeters);
        if (dm.abs() < 0.05) return  ('+0', colors.textSecondary);
        return (
          '${dm >= 0 ? '+' : ''}${dm.round()}',
          dm >= 0 ? colors.good : colors.bad,
        );
      }
      if (d.abs() < 0.05) return  ('+0', colors.textSecondary);
      return (
        '${d >= 0 ? '+' : ''}${d.round()}',
        d >= 0 ? colors.good : colors.bad,
      );
    }

    (String, Color)? smashDelta() {
      if (last == null || prev == null) return null;
      final d = last.smashFactor - prev.smashFactor;
      if (d.abs() < 0.005) return  ('+0.00', colors.textSecondary);
      return (
        '${d >= 0 ? '+' : ''}${d.toStringAsFixed(2)}',
        d >= 0 ? colors.good : colors.bad,
      );
    }

    String smashAvg() {
      if (shots.isEmpty) return '';
      final sum = shots.map((s) => s.smashFactor).reduce((a, b) => a + b);
      return (sum / shots.length).toStringAsFixed(2);
    }

    final carryUnit = Units.unitLabel(useMeters);
    final apexUnit = useMeters ? 'm' : 'ft';

    String apexAvg() {
      if (shots.isEmpty) return '';
      final sum = shots.map(apexOf).reduce((a, b) => a + b);
      final avgFt = sum / shots.length;
      return useMeters
          ? Units.value(avgFt * 0.3048, true)
          : metric0(avgFt);
    }

    (String, Color)? deltaFor(
      double Function(Shot) pick, {
      bool smash = false,
      bool distance = false,
      bool apex = false,
    }) {
      if (smash) return smashDelta();
      if (apex) {
        final d = delta(apexOf);
        if (d == null) return null;
        final dm = Units.toDisplay(apexOf(last!) - apexOf(prev!), useMeters);
        if (dm.abs() < 0.05) return  ('+0', colors.textSecondary);
        return (
          '${dm >= 0 ? '+' : ''}${dm.round()}',
          dm >= 0 ? colors.good : colors.bad,
        );
      }
      return delta(pick, distance: distance);
    }

    Widget tile(
      String title,
      String value,
      String unit,
      double Function(Shot) pick, {
      bool smash = false,
      bool distance = false,
      bool apex = false,
      Color? valueColor,
    }) {
      final d = deltaFor(pick, smash: smash, distance: distance, apex: apex);
      return MetricTile(
        label: title,
        value: value,
        unit: unit,
        deltaText: d?.$1,
        deltaColor: d?.$2,
        valueColor: valueColor ?? colors.textPrimary,
      );
    }

    return [
      tile('CLUB SPEED', average((s) => s.clubSpeedMph), 'mph',
          (s) => s.clubSpeedMph),
      tile('BALL SPEED', average((s) => s.ballSpeedMph), 'mph',
          (s) => s.ballSpeedMph),
      tile('SMASH', smashAvg(), '', (s) => s.smashFactor, smash: true),
      tile(
        'CARRY (AVG)',
        average((s) => s.carryYards, distance: true),
        carryUnit,
        (s) => s.carryYards,
        distance: true,
        valueColor: colors.accent,
      ),
      tile(
        'TOTAL (AVG)',
        average((s) => s.totalYards, distance: true),
        carryUnit,
        (s) => s.totalYards,
        distance: true,
      ),
      tile('APEX', apexAvg(), apexUnit, apexOf, apex: true),
    ];
  }
}

class _HitShotButton extends StatefulWidget {
  const _HitShotButton({required this.connected});

  final bool connected;

  @override
  State<_HitShotButton> createState() => _HitShotButtonState();
}

class _HitShotButtonState extends State<_HitShotButton> {
  bool _inFlight = false;

  Future<void> _hit(SimState state) async {
    if (_inFlight) return;
    setState(() => _inFlight = true);
    try {
      await state.hitShot();
    } finally {
      if (mounted) setState(() => _inFlight = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = SimStateScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: widget.connected ? () => _hit(state) : null,
          style: FilledButton.styleFrom(
            backgroundColor: colors.accentFill,
            disabledBackgroundColor: colors.surfaceHigh,
            foregroundColor: colors.onAccent,
            disabledForegroundColor: colors.textSecondary,
            minimumSize: const Size.fromHeight(56),
            textStyle: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          child: _inFlight
              ?  SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.onAccent,
                  ),
                )
              : const Text('HIT SHOT'),
        ),
        if (!widget.connected) ...[
          const SizedBox(height: 8),
          const _NotConnectedBanner(),
        ],
      ],
    );
  }
}

class _NotConnectedBanner extends StatelessWidget {
  const _NotConnectedBanner();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: 'Open Connect tab',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => SimStateScope.of(context).openTab(4),
        child: Ink(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: colors.stroke),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: SizedBox(
              height: 24,
              child: Row(
                children: [
                  Icon(LucideIcons.bluetoothOff,
                      size: 18, color: colors.warn),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Not connected. Open Connect',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  Icon(LucideIcons.chevronRight,
                      size: 18, color: colors.textSecondary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionTable extends StatelessWidget {
  const _SessionTable({required this.shots});

  final List<Shot> shots;

  @override
  Widget build(BuildContext context) {
    return _SectionTitleHost(
      title: 'SHOT LOG',
      child: shots.isEmpty
          ? const _EmptyState()
          : ShotTable(shots: shots),
    );
  }
}

/// Wraps a titled section in the standard surface card look.
class _SectionTitleHost extends StatelessWidget {
  const _SectionTitleHost({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            title,
            style: AppType.section(colors),
          ),
        ),
        child,
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.stroke),
      ),
      child: Column(
        children: [
          Icon(LucideIcons.circleDot,
              size: 40, color: colors.textSecondary),
          const SizedBox(height: 10),
          Text(
            'No shots yet. Hit one.',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ends the session in progress. Shots are kept: they stay saved on the
/// phone until the PC upload script has stored them.
class _EndSessionButton extends StatelessWidget {
  const _EndSessionButton();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: TextButton(
        onPressed: () => _confirm(context),
        child: Text(
          'END SESSION',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: colors.textSecondary,
          ),
        ),
      ),
    );
  }

  void _confirm(BuildContext context) {
    final colors = context.colors;
    final state = SimStateScope.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.surfaceHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.stroke),
        ),
        title: const Text(
          'End session?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'The next shot starts a new session. These shots stay saved on '
          'this phone until you upload them to your PC.',
          style: TextStyle(fontSize: 13, color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: colors.accentFill),
            onPressed: () {
              state.endSession();
              Navigator.of(dialogContext).pop();
            },
            child: Text(
              'End session',
              style: TextStyle(color: colors.onAccent),
            ),
          ),
        ],
      ),
    );
  }
}
