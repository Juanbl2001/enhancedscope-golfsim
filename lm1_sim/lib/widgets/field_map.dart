import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/shot.dart';
import '../theme/app_theme.dart';

/// Landing-area map: dots per shot at (offline, carry), a ±1σ dispersion
/// ellipse for the selected club, distance markers every 25 yds and a target
/// line. Pannable/zoomable so tight clusters can be inspected.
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
        // Force a portrait-ish canvas even if there's spare height, so the
        // range reads like a real top-down range. Extra height is kept.
        final h = math.max(w * 1.35, constraints.maxHeight);

        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: InteractiveViewer(
            panEnabled: true,
            scaleEnabled: true,
            maxScale: 6,
            boundaryMargin: const EdgeInsets.all(80),
            child: SizedBox(
              width: w,
              height: h,
              child: CustomPaint(
                painter: FieldPainter(
                  shots: shots,
                  stats: stats,
                  allMode: allMode,
                  clubColors: clubColors,
                  topPad: _topPad,
                  bottomPad: _bottomPad,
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
    required this.topPad,
    required this.bottomPad,
  });

  final List<Shot> shots;
  final ShotStats stats;
  final bool allMode;
  final Map<String, Color> clubColors;
  final double topPad;
  final double bottomPad;

  @override
  void paint(Canvas canvas, Size size) {
    _paintField(canvas, size);
    _paintMarkers(canvas, size);
    if (!allMode && shots.isNotEmpty) {
      _paintEllipse(canvas, size);
    }
    _paintNumberedBadges(canvas, size);
  }

  // ---- scale helpers -------------------------------------------------

  /// Uniform px-per-yard so distances/ellipses are not distorted.
  double _pxPerYard(Size size) {
    final maxCarry =
        shots.fold<double>(0, (m, s) => math.max(m, s.carryYards));
    var range = math.max(
        maxCarry + 25, stats.avgCarryYards + stats.carryStdDev + 15);
    range = ((range / 25).ceil() * 25) + 25.0; // nice markers + headroom

    final maxOffline = shots.fold<double>(
        0, (m, s) => math.max(m, (s.modeledOfflineYards ?? 0).abs()));
    final halfW =
        math.max(35, math.max(maxOffline * 1.3, stats.lateralRadius * 1.8));

    final vScale = (size.height - topPad - bottomPad) / range;
    final hScale = size.width / (2 * halfW);
    return math.min(vScale, hScale);
  }

  /// Yards (dx right+, dy downrange+) -> canvas offset, tee at bottom.
  Offset _toCanvas(Offset yards, Size size) {
    final ppy = _pxPerYard(size);
    final originY = size.height - bottomPad;
    return Offset(
        size.width / 2 + yards.dx * ppy, originY - yards.dy * ppy);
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
          colors: [Color(0xFF2F3E22), Color(0xFF1C2716)],
        ).createShader(rect),
    );

    final ppy = _pxPerYard(size);
    final usable = size.height - topPad - bottomPad;

    // Subtle fairway stripes: alternating lighter bands every 15 yds.
    final stripePaint = Paint()..color = Colors.white.withValues(alpha: 0.03);
    const stripeYards = 15.0;
    for (double y = 0; y * ppy <= usable + 1; y += stripeYards * 2) {
      final top = size.height - bottomPad - (y + stripeYards) * ppy;
      canvas.drawRect(
        Rect.fromLTWH(0, top, size.width, stripeYards * ppy),
        stripePaint,
      );
    }

    // Distance markers every 25 yds.
    final maxRange = usable / ppy;
    for (int d = 25; d <= maxRange; d += 25) {
      final y = size.height - bottomPad - d * ppy;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.10)
          ..strokeWidth = 1,
      );
      _drawLabel(canvas, '$d', Offset(size.width - 22, y - 15),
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

    // Tee pad.
    canvas.drawRect(
      Rect.fromLTWH(size.width / 2 - 14, size.height - bottomPad, 28, 8),
      Paint()..color = AppColors.accent.withValues(alpha: 0.55),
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
    _drawCenterLabel(canvas, center,
        'avg ${stats.avgCarryYards.round()} y');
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
      old.clubColors != clubColors;
}
