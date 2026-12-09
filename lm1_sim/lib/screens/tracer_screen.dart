// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/shot.dart';
import '../state/sim_state.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';
import '../trajectory/ball_flight.dart';
import '../widgets/tracer_side_view.dart';
import '../widgets/tracer_top_view.dart';

/// Trackman-style animated ball-flight tracer for the most recent shot.
///
/// Two synchronized views (side arc on top, overhead range view below) are
/// drawn by one shared AnimationController so the tracer arrives in both at
/// the same instant. The controller is keyed on the shot id, so every new
/// shot re-animates from zero.
class TracerScreen extends StatefulWidget {
  const TracerScreen({super.key});

  @override
  State<TracerScreen> createState() => _TracerScreenState();
}

class _TracerScreenState extends State<TracerScreen> {
  /// Position in the browsed shot list (0 = newest).
  int _index = 0;

  /// Newest shot id seen at the last state change — used to detect a fresh
  /// shot arriving and snap the view back to it.
  String? _lastNewestId;

  /// Shots this screen browses: the selected club's shots, falling back to
  /// all session shots when the club has none yet.
  List<Shot> _shots(SimState state) {
    final club = state.selectedClubShots;
    return club.isNotEmpty ? club : state.shots;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // SimStateScope is an InheritedNotifier, so this runs every time the
    // state notifies (new shot, club change, clear session).
    final state = SimStateScope.of(context);
    final shots = _shots(state);
    if (shots.isNotEmpty) {
      final newest = shots.first.id;
      if (_lastNewestId != null && newest != _lastNewestId) {
        _index = 0; // a new shot landed → follow it
      }
      _lastNewestId = newest;
    } else {
      _lastNewestId = null;
    }
    if (_index >= shots.length) _index = 0;
  }

  @override
  Widget build(BuildContext context) {
    final state = SimStateScope.of(context);
    final shots = _shots(state);

    if (shots.isEmpty) return const _EmptyState();

    return Column(
      children: [
        _Header(
          clubLabel: state.selectedClub.label,
          fallback: state.selectedClubShots.isEmpty,
          index: _index,
          count: shots.length,
          onPrev: _index < shots.length - 1
              ? () => setState(() => _index++)
              : null,
          onNext: _index > 0 ? () => setState(() => _index--) : null,
        ),
        // Both views share one AnimationController inside
        // _FlightAnimation, so the tracers arrive in sync.
        Expanded(
          child: _FlightAnimation(shot: shots[_index], useMeters: state.useMeters),
        ),
        _MetricsRow(shot: shots[_index], useMeters: state.useMeters),
        const SizedBox(height: 6),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Header with previous/next shot browsing.
// ---------------------------------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({
    required this.clubLabel,
    required this.fallback,
    required this.index,
    required this.count,
    required this.onPrev,
    required this.onNext,
  });

  final String clubLabel;
  final bool fallback;
  final int index;
  final int count;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Row(
        children: [
          Text(
            clubLabel,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          if (fallback) ...[
            const SizedBox(width: 6),
            const _Tag('last shot'),
          ],
          const Spacer(),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onPrev,
            icon: Icon(LucideIcons.chevronLeft, color: colors.textPrimary),
            tooltip: 'Previous shot',
          ),
          Text(
            '$count shots',
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onNext,
            icon: Icon(LucideIcons.chevronRight, color: colors.textPrimary),
            tooltip: 'Next shot',
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Synchronized animation for both views. Keyed on shot id upstream so a new
// shot remounts this widget and restarts the controller.
// ---------------------------------------------------------------------------

class _FlightAnimation extends StatefulWidget {
  const _FlightAnimation({required this.shot, required this.useMeters});

  final Shot shot;

  /// Labels convert to meters when on; geometry stays in yards.
  final bool useMeters;

  @override
  State<_FlightAnimation> createState() => _FlightAnimationState();
}

class _FlightAnimationState extends State<_FlightAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..forward();

  /// easeOutCubic — the tracer shoots out fast and eases into the landing.
  late final Animation<double> _anim = CurvedAnimation(
    parent: _controller,
    curve: const _EaseOutCubic(),
  );

  @override
  void didUpdateWidget(_FlightAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shot.id != widget.shot.id) {
      _controller
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final p = _anim.value;
        return Column(
          children: [
            Expanded(
              flex: 5,
              child: _Card(
                label: 'SIDE VIEW',
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: TracerSideView(
                      shot: widget.shot, progress: p,
                      useMeters: widget.useMeters),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              flex: 4,
              child: _Card(
                label: 'TOP VIEW',
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: TracerTopView(
                      shot: widget.shot, progress: p,
                      useMeters: widget.useMeters),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Same easing as [easeOutCubic] in trajectory/ball_flight.dart, as an
/// Animation curve so CurvedAnimation can apply it.
class _EaseOutCubic extends Curve {
  const _EaseOutCubic();

  @override
  double transformInternal(double t) => easeOutCubic(t);
}

// ---------------------------------------------------------------------------
// Cards, metrics row, empty state, small bits.
// ---------------------------------------------------------------------------

class _Card extends StatelessWidget {
  const _Card({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Text(
              label,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _MetricsRow extends StatelessWidget {
  const _MetricsRow({required this.shot, required this.useMeters});

  final Shot shot;

  /// Distances convert to meters when on; apex converts ft→m; launch stays °.
  final bool useMeters;

  @override
  Widget build(BuildContext context) {
    final apex = shot.modeledApexFeet ?? estimateApexFeet(shot.carryYards);
    final launch = shot.modeledLaunchAngleDeg ?? fallbackLaunchAngleDeg;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          _Metric('BALL', shot.ballSpeedMph.round().toString()),
          _Metric(
              'CARRY',
              Units.dist(shot.carryYards, useMeters)),
          _Metric(
              'TOTAL',
              Units.dist(shot.totalYards, useMeters)),
          _Metric(
              useMeters
                  ? Units.dist(apex * 0.3048, true)
                  : '${apex.round()} ft',
              'APEX',
              est: true),
          _Metric('${launch.round()}°', 'LAUNCH', est: true),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.value, this.label, {this.est = false});

  /// When [est] is true the constructor is called as
  /// `_Metric('103 ft', 'APEX', est: true)` — value is the big number,
  /// label the small caption below it.
  final String value;
  final String label;
  final bool est;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              if (est) const _EstTag(),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tiny superscript "est" marking LM1-unmeasured (modeled) numbers.
class _EstTag extends StatelessWidget {
  const _EstTag();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      margin: const EdgeInsets.only(left: 2, top: 1),
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        'est',
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: 7,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return  Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.trendingUp, size: 44, color: colors.textSecondary),
          const SizedBox(height: 10),
          Text(
            'No shots yet',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Hit a shot in the Range to see its tracer',
            style: TextStyle(color: colors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
