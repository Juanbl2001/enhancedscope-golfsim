import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/hole_design.dart';
import '../models/shot.dart';
import '../state/sim_state.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';

/// Landing-area map: a top-down golf hole (rough, fairway with mowing
/// stripes, bunkers, green + flag — shaped by [HoleDesign]) with dots per
/// shot at (offline, carry), a ±1σ dispersion ellipse for the selected
/// club, distance markers every 25 yds and a target line. Pannable/zoomable
/// so tight clusters can be inspected.
class FieldMap extends StatelessWidget {
  const FieldMap({
    super.key,
    required this.shots,
    required this.stats,
    required this.allMode,
    required this.clubColors,
  });

  /// Shots to plot (already filtered by the screen's mode).
  final List<Shot> shots;
  final ShotStats stats;

  /// True when the ALL chip is active — dots are colored per club and the
  /// dispersion ellipse is hidden.
  final bool allMode;

  /// clubId -> color, used in ALL mode.
  final Map<String, Color> clubColors;

  static const _topPad = 44.0;
  static const _bottomPad = 34.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final state = SimStateScope.of(context);
        final useMeters = state.useMeters;
        // Force a portrait-ish canvas even if there's spare height, so the
        // range reads like a real top-down range. Extra height is kept.
        final h = math.max(w * 1.35, constraints.maxHeight);

        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: InteractiveViewer(
            panEnabled: true,
            scaleEnabled: true,
            // Never zoom out below 1:1 — the canvas always fills the frame,
            // so no floating container rectangle over the background.
            minScale: 1.0,
            maxScale: 6.0,
            // The canvas may be taller than the viewport (portrait sizing),
            // so the child sizes itself and panning reaches the overflow.
            constrained: false,
            boundaryMargin: const EdgeInsets.all(500),
            child: SizedBox(
              width: w,
              height: h,
              child: CustomPaint(
                painter: FieldPainter(
                  shots: shots,
                  stats: stats,
                  allMode: allMode,
                  clubColors: clubColors,
                  holeDesign: state.holeDesign,
                  topPad: _topPad,
                  bottomPad: _bottomPad,
                  useMeters: useMeters,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class FieldPainter extends CustomPainter {
  FieldPainter({
    required this.shots,
    required this.stats,
    required this.allMode,
    required this.clubColors,
    required this.holeDesign,
    required this.topPad,
    required this.bottomPad,
    this.useMeters = false,
  });

  final List<Shot> shots;
  final ShotStats stats;
  final bool allMode;
  final Map<String, Color> clubColors;

  /// Background hole geometry (rough/fairway/bunkers/green). Shots always
  /// plot at their real spots — the design never moves a dot.
  final HoleDesign holeDesign;

  final double topPad;
  final double bottomPad;

  /// Labels convert to meters when on; geometry stays in yards.
  final bool useMeters;

  // ---- hole palette ---------------------------------------------------
  static const _roughTop = Color(0xFF1C2716);
  static const _roughBottom = Color(0xFF17200F);
  static const _fairway = Color(0xFF2F3E22);
  static const _green = Color(0xFF475C31);
  static const _greenEdge = Color(0xFF26331B);
  static const _teeBox = Color(0xFF25301D);
  static const _teeEdge = Color(0xFF3B4A2C);
  static const _sand = Color(0xFFC9C39B);
  static const _sandEdge = Color(0xFF6E6A4A);

  @override
  void paint(Canvas canvas, Size size) {
    _ppyCache = null; // one scale per paint pass
    _paintField(canvas, size);
    _paintMarkers(canvas, size);
    if (!allMode && shots.isNotEmpty) {
      _paintEllipse(canvas, size);
    }
    _paintNumberedBadges(canvas, size);
  }

  // ---- scale helpers -------------------------------------------------

  /// Uniform px-per-yard so distances/ellipses are not distorted.
  /// Memoized per paint pass (the fairway path samples it heavily).
  double? _ppyCache;

  double _pxPerYard(Size size) {
    final cached = _ppyCache;
    if (cached != null) return cached;

    // Marker step: 25 yd, or 25 m (≈27.3 yd) when labels are meters.
    final step = useMeters ? Units.mToYards(25) : 25.0;
    final maxCarry =
        shots.fold<double>(0, (m, s) => math.max(m, s.carryYards));
    var range = math.max(
        maxCarry + step, stats.avgCarryYards + stats.carryStdDev + 15);
    // Always fit the whole hole, not just the longest shot.
    range = math.max(range, holeDesign.greenDistanceYards + 14);
    range = ((range / step).ceil() * step) + step; // nice markers + headroom

    final maxOffline = shots.fold<double>(
        0, (m, s) => math.max(m, (s.modeledOfflineYards ?? 0).abs()));
    // Lateral room for the hole too: a dogleg sweeps the green sideways.
    final holeHalf =
        _doglegShiftYards.abs() + holeDesign.fairwayWidthYards / 2 + 12;
    final halfW = math.max(35,
        math.max(math.max(maxOffline * 1.3, stats.lateralRadius * 1.8), holeHalf));

    final vScale = (size.height - topPad - bottomPad) / range;
    final hScale = size.width / (2 * halfW);
    return _ppyCache = math.min(vScale, hScale);
  }

  /// Yards (dx right+, dy downrange+) -> canvas offset, tee at bottom.
  Offset _toCanvas(Offset yards, Size size) {
    final ppy = _pxPerYard(size);
    final originY = size.height - bottomPad;
    return Offset(
        size.width / 2 + yards.dx * ppy, originY - yards.dy * ppy);
  }

  // ---- hole geometry -------------------------------------------------

  /// Signed lateral offset of the green (right+). Capped so wide doglegs
  /// don't crush the px-per-yard scale.
  double get _doglegShiftYards {
    final mag = math.min(holeDesign.greenDistanceYards * 0.28, 48.0);
    return switch (holeDesign.dogleg) {
      Dogleg.none => 0.0,
      Dogleg.left => -mag,
      Dogleg.right => mag,
    };
  }

  /// Fairway centerline offset at downrange distance [d] (yards): straight
  /// for the first ~40% of the hole, then a smooth quadratic bend toward
  /// the green.
  double _centerlineOffsetYards(double d) {
    final shift = _doglegShiftYards;
    if (shift == 0) return 0;
    final len = holeDesign.greenDistanceYards;
    final straight = len * 0.4;
    if (d <= straight) return 0;
    final t = ((d - straight) / (len - straight)).clamp(0.0, 1.0);
    return shift * t * t;
  }

  /// Fairway ribbon from tee to green as a sampled polygon.
  Path _fairwayPath(Size size) {
    final half = holeDesign.fairwayWidthYards / 2;
    final len = holeDesign.greenDistanceYards;
    const steps = 24;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final d = len * i / steps;
      final o = _toCanvas(Offset(_centerlineOffsetYards(d) - half, d), size);
      if (i == 0) {
        path.moveTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    for (var i = steps; i >= 0; i--) {
      final d = len * i / steps;
      final o = _toCanvas(Offset(_centerlineOffsetYards(d) + half, d), size);
      path.lineTo(o.dx, o.dy);
    }
    return path..close();
  }

  // ---- field ---------------------------------------------------------

  void _paintField(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_roughTop, _roughBottom],
        ).createShader(rect),
    );

    // Fairway ribbon with a faint cut-edge outline.
    final fairway = _fairwayPath(size);
    canvas.drawPath(fairway, Paint()..color = _fairway);
    canvas.drawPath(
      fairway,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.08),
    );

    // Mowing stripes: alternating lighter bands every 15 yds, clipped to
    // the ribbon so they follow the bend.
    final ppy = _pxPerYard(size);
    final len = holeDesign.greenDistanceYards;
    final originY = size.height - bottomPad;
    final stripePaint = Paint()..color = Colors.white.withValues(alpha: 0.04);
    const stripeYards = 15.0;
    canvas.save();
    canvas.clipPath(fairway);
    for (double d = 0; d < len; d += stripeYards * 2) {
      canvas.drawRect(
        Rect.fromLTRB(0, originY - (d + stripeYards) * ppy, size.width,
            originY - d * ppy),
        stripePaint,
      );
    }
    canvas.restore();

    _paintBunkers(canvas, size);
    _paintGreen(canvas, size);

    // Distance markers at the unit's step (25 yd / 25 m), labels converted.
    final maxRange = (size.height - topPad - bottomPad) / ppy;
    final markerStep = useMeters ? Units.mToYards(25.0) : 25.0;
    for (double d = markerStep; d <= maxRange; d += markerStep) {
      final y = size.height - bottomPad - d * ppy;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.10)
          ..strokeWidth = 1,
      );
      final label = useMeters ? Units.yardsToM(d).round() : d.round();
      _drawLabel(canvas, '$label', Offset(size.width - 22, y - 15),
          color: Colors.white.withValues(alpha: 0.55), fontSize: 10);
    }

    // Center target line with a chevron tip.
    final tip = Offset(size.width / 2, topPad * 0.4);
    canvas.drawLine(
      Offset(size.width / 2, size.height - bottomPad),
      tip,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.28)
        ..strokeWidth = 1.5,
    );
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx - 5, tip.dy + 9)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(tip.dx + 5, tip.dy + 9)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );

    // Tee box: slightly lighter than the rough, thin border.
    final teeHalfW = math.max(3.5 * ppy, 14.0);
    final teeH = math.max(3.5 * ppy, 10.0);
    final teeRect = Rect.fromCenter(
      center: Offset(size.width / 2, originY - teeH / 2),
      width: teeHalfW * 2,
      height: teeH,
    );
    final tee = RRect.fromRectAndRadius(
      teeRect,
      Radius.circular(math.min(5.0, teeH / 3)),
    );
    canvas.drawRRect(tee, Paint()..color = _teeBox);
    canvas.drawRRect(
      tee,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _teeEdge,
    );
  }

  /// Bunkers: left/right mid-fairway edge per the setting, plus one
  /// greenside pot when "both".
  void _paintBunkers(Canvas canvas, Size size) {
    final b = holeDesign.bunkers;
    if (b == Bunkers.none) return;
    final half = holeDesign.fairwayWidthYards / 2;
    final len = holeDesign.greenDistanceYards;
    final mid = len * 0.5;

    if (b == Bunkers.left || b == Bunkers.both) {
      _drawBunker(
        canvas,
        size,
        Offset(_centerlineOffsetYards(mid) - half - 2, mid),
        5.5,
        3.5,
        -18,
      );
    }
    if (b == Bunkers.right || b == Bunkers.both) {
      _drawBunker(
        canvas,
        size,
        Offset(_centerlineOffsetYards(mid) + half + 2, mid),
        5.5,
        3.5,
        18,
      );
    }
    if (b == Bunkers.both) {
      // Greenside pot, front-right of the green.
      _drawBunker(
        canvas,
        size,
        Offset(_centerlineOffsetYards(len) + half * 0.9, len - 6),
        4.5,
        3.0,
        12,
      );
    }
  }

  /// A muted sand kidney: two fused ovals, thin darker outline.
  void _drawBunker(Canvas canvas, Size size, Offset yards, double rxYards,
      double ryYards, double angleDeg) {
    final ppy = _pxPerYard(size);
    final c = _toCanvas(yards, size);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angleDeg * math.pi / 180);
    final main = Rect.fromCenter(
      center: Offset.zero,
      width: rxYards * 2 * ppy,
      height: ryYards * 2 * ppy,
    );
    final bump = Rect.fromCenter(
      center: Offset(rxYards * 0.45 * ppy, 0),
      width: rxYards * 1.1 * ppy,
      height: ryYards * 0.9 * ppy,
    );
    final shape = Path.combine(
      PathOperation.union,
      Path()..addOval(main),
      Path()..addOval(bump),
    );
    canvas.drawPath(shape, Paint()..color = _sand);
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _sandEdge,
    );
    canvas.restore();
  }

  /// The green: a smooth oval at the configured distance with a flagstick
  /// and a small tracer-orange flag at its center.
  void _paintGreen(Canvas canvas, Size size) {
    final len = holeDesign.greenDistanceYards;
    final halfW = math.min(10.0, math.max(6.0, len * 0.07));
    final halfD = halfW * 1.3;
    final center = _toCanvas(Offset(_centerlineOffsetYards(len), len), size);
    final oval = Rect.fromCenter(
      center: center,
      width: halfW * 2 * _pxPerYard(size),
      height: halfD * 2 * _pxPerYard(size),
    );
    canvas.drawOval(oval, Paint()..color = _green);
    canvas.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _greenEdge,
    );

    // Flagstick + flag.
    final stickTop = center.translate(0, -18);
    canvas.drawLine(
      center,
      stickTop,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 1.5,
    );
    canvas.drawPath(
      Path()
        ..moveTo(stickTop.dx, stickTop.dy)
        ..lineTo(stickTop.dx + 9, stickTop.dy + 3)
        ..lineTo(stickTop.dx, stickTop.dy + 6)
        ..close(),
      Paint()..color = AppColors.tracer,
    );
  }

  // ---- shot dots -----------------------------------------------------

  void _paintMarkers(Canvas canvas, Size size) {
    final n = shots.length;
    for (var i = 0; i < n; i++) {
      final shot = shots[i]; // newest first
      final offline = shot.modeledOfflineYards ?? 0;
      final center = _toCanvas(Offset(offline, shot.carryYards), size);

      // Alpha encodes recency: newest fully opaque, fading back through the
      // session so the map shows both position and sequence.
      final recency = n <= 1 ? 1.0 : 1 - (i / (n - 1)) * 0.55;
      Color color;
      if (allMode) {
        color = clubColors[shot.clubId] ?? AppColors.accent;
      } else {
        // Dispersion from club average: good ≤5, warn ≤12, else bad.
        final d = math.sqrt(
          math.pow(offline - stats.avgOfflineYards, 2) +
              math.pow(shot.carryYards - stats.avgCarryYards, 2),
        );
        color = d <= 5
            ? AppColors.good
            : d <= 12
                ? AppColors.warn
                : AppColors.bad;
      }

      canvas.drawCircle(
        center,
        5.2,
        Paint()..color = color.withValues(alpha: 0.25 * recency + 0.2),
      );
      canvas.drawCircle(
        center,
        3.6,
        Paint()..color = color.withValues(alpha: 0.5 + 0.5 * recency),
      );
      canvas.drawCircle(
        center,
        3.6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.35),
      );
    }
  }

  /// Numbered badges on the five newest shots (1 = newest), drawn last so
  /// they sit above the dots.
  void _paintNumberedBadges(Canvas canvas, Size size) {
    final count = math.min(5, shots.length);
    for (var k = 0; k < count; k++) {
      final shot = shots[k];
      final center =
          _toCanvas(Offset(shot.modeledOfflineYards ?? 0, shot.carryYards), size);
      canvas.drawCircle(
        center,
        7.5,
        Paint()..color = Colors.white.withValues(alpha: 0.92),
      );
      final tp = TextPainter()
        ..text = TextSpan(
          text: '${k + 1}',
          style: const TextStyle(
            color: AppColors.bg,
            fontSize: 9,
            fontWeight: FontWeight.w800,
          ),
        )
        ..textDirection = TextDirection.ltr
        ..layout();
      tp.paint(
        canvas,
        Offset(center.dx - tp.width / 2, center.dy - tp.height / 2 - 1),
      );
    }
  }

  // ---- dispersion ellipse --------------------------------------------

  void _paintEllipse(Canvas canvas, Size size) {
    final ppy = _pxPerYard(size);
    final center =
        _toCanvas(Offset(stats.avgOfflineYards, stats.avgCarryYards), size);
    final rx = stats.lateralRadius * ppy; // ±1σ lateral reach
    final ry = math.max(stats.carryStdDev, 3.0) * ppy; // longitudinal ±1σ

    final oval =
        Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
    canvas.drawOval(
      oval,
      Paint()..color = AppColors.accent.withValues(alpha: 0.15),
    );

    // Dashed accent stroke around the ±1σ area.
    final path = Path()..addOval(oval);
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = AppColors.accent.withValues(alpha: 0.85);
    for (final metric in path.computeMetrics()) {
      const dash = 7.0;
      const gap = 6.0;
      var dist = 0.0;
      while (dist < metric.length) {
        final end = math.min(dist + dash, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), dashPaint);
        dist = end + gap;
      }
    }

    // "±1σ" tag near the ellipse edge + center label with club avg carry.
    _drawLabel(
      canvas,
      '±1σ',
      Offset(center.dx + rx * 0.7, center.dy - ry - 6),
      color: AppColors.accent.withValues(alpha: 0.8),
      fontSize: 10,
    );
    _drawCenterLabel(
        canvas,
        center,
        'avg ${Units.dist(stats.avgCarryYards, useMeters, suffixYd: ' y', suffixM: ' m')}');
  }

  void _drawCenterLabel(Canvas canvas, Offset center, String text) {
    final tp = TextPainter()
      ..text = TextSpan(
        text: text,
        style: const TextStyle(
          color: AppColors.accent,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      )
      ..textDirection = TextDirection.ltr
      ..layout();
    final pos = Offset(center.dx - tp.width / 2, center.dy - tp.height / 2);
    canvas.drawRect(
      Rect.fromLTWH(pos.dx - 4, pos.dy - 3, tp.width + 8, tp.height + 6),
      Paint()..color = const Color(0xCC10160C),
    );
    tp.paint(canvas, pos);
  }

  void _drawLabel(Canvas canvas, String text, Offset pos,
      {required Color color, required double fontSize}) {
    final tp = TextPainter()
      ..text = TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        ),
      )
      ..textDirection = TextDirection.ltr
      ..layout();
    tp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant FieldPainter old) =>
      old.shots != shots ||
      old.stats != stats ||
      old.allMode != allMode ||
      old.clubColors != clubColors ||
      old.holeDesign != holeDesign ||
      old.useMeters != useMeters;
}
