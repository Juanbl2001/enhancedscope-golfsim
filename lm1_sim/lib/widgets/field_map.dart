import 'dart:math' as math;
import 'dart:ui' show PathMetric;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/hole_design.dart';
import '../models/shot.dart';
import '../state/sim_state.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';

/// Landing-area map: a top-down desert golf hole (sandy rough with bushes,
/// lush striped fairway with an organic edge and fringe, bunker pits, a
/// modest green with a flag — shaped by [HoleDesign]) with dots per shot at
/// (offline, carry), a ±1σ dispersion ellipse for the selected club,
/// distance markers and a dashed center line. Pannable/zoomable.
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
        final h = math.max(w * 1.35, constraints.maxHeight);

        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: InteractiveViewer(
            panEnabled: true,
            scaleEnabled: true,
            minScale: 1.0,
            maxScale: 6.0,
            constrained: false,
            // Zero margin: the map must always cover the card. Panning only
            // reaches the canvas's own overflow (it is taller than the
            // viewport), never empty space around it.
            boundaryMargin: EdgeInsets.zero,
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

  /// Background hole geometry. Shots always plot at their real spots.
  final HoleDesign holeDesign;

  final double topPad;
  final double bottomPad;
  final bool useMeters;

  // ---- desert-course palette -----------------------------------------
  static const _roughTop = Color(0xFFC2A273);
  static const _roughBottom = Color(0xFFAD8C5E);
  static const _speckDark = Color(0xFF8E6F45);
  static const _speckLight = Color(0xFFDCC094);
  static const _bush = Color(0xFF3F5A2B);
  static const _bushLight = Color(0xFF5C7C3F);
  static const _fringe = Color(0xFF86AC58);
  static const _fairway = Color(0xFF5E8E3E);
  static const _greenSurface = Color(0xFF73AD47);
  static const _sand = Color(0xFFD9C48F);
  static const _sandShade = Color(0xFFB49A62);
  static const _sandRim = Color(0xFFECDFB8);
  static const _tee = Color(0xFF82B350);

  @override
  void paint(Canvas canvas, Size size) {
    _ppyCache = null;
    _paintRough(canvas, size);
    _paintFairway(canvas, size);
    _paintBunkers(canvas, size);
    _paintGreen(canvas, size);
    _paintMarkers(canvas, size);
    if (!allMode && shots.isNotEmpty) {
      _paintEllipse(canvas, size);
    }
    _paintNumberedBadges(canvas, size);
  }

  // ---- scale helpers -------------------------------------------------

  double? _ppyCache;

  double _pxPerYard(Size size) {
    final cached = _ppyCache;
    if (cached != null) return cached;

    final step = useMeters ? Units.mToYards(25) : 25.0;
    final maxCarry =
        shots.fold<double>(0, (m, s) => math.max(m, s.carryYards));
    var range = math.max(
        maxCarry + step, stats.avgCarryYards + stats.carryStdDev + 15);
    range = math.max(range, holeDesign.greenDistanceYards + 14);
    range = ((range / step).ceil() * step) + step;

    final maxOffline = shots.fold<double>(
        0, (m, s) => math.max(m, (s.modeledOfflineYards ?? 0).abs()));
    // Lateral room: the fairway plus rough on both sides, or the shots'
    // spread, whichever is wider.
    final halfW = math.max(
      holeDesign.fairwayWidthYards * 1.15,
      math.max(
        math.max(maxOffline * 1.3, stats.lateralRadius * 1.8),
        30,
      ),
    );

    final vScale = (size.height - topPad - bottomPad) / range;
    final hScale = size.width / (2 * halfW);
    return _ppyCache = math.min(vScale, hScale);
  }

  Offset _toCanvas(Offset yards, Size size) {
    final ppy = _pxPerYard(size);
    final originY = size.height - bottomPad;
    return Offset(
        size.width / 2 + yards.dx * ppy, originY - yards.dy * ppy);
  }

  // ---- hole geometry -------------------------------------------------

  /// Fairway half-width in px: the design's width in yards, drawn at the
  /// same scale as the shot dots.
  double _fairwayHalfPx(Size size) =>
      holeDesign.fairwayWidthYards / 2 * _pxPerYard(size);

  Offset _teePoint(Size size) =>
      Offset(size.width / 2, size.height - bottomPad);

  /// Green center in canvas coordinates, on the hole's center line.
  Offset _greenPoint(Size size) => Offset(size.width / 2,
      size.height - bottomPad - holeDesign.greenDistanceYards * _pxPerYard(size));

  /// The hole's center line: straight from the tee to the green.
  Path _centerline(Size size) {
    final tee = _teePoint(size);
    final green = _greenPoint(size);
    return Path()
      ..moveTo(tee.dx, tee.dy)
      ..lineTo(green.dx, green.dy);
  }

  /// A smooth taper along the centerline between two path distances: the
  /// half-width eases from [wFrom] to [wTo] with a smoothstep, so the
  /// fairway narrows into the rounded green and tee clearings instead of
  /// ending in a straight cut.
  Path _taper(PathMetric metric, double from, double to, double wFrom,
      double wTo) {
    const steps = 28;
    final left = <Offset>[];
    final right = <Offset>[];
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final e = t * t * (3 - 2 * t); // smoothstep
      final w = wFrom + (wTo - wFrom) * e;
      final tan = metric.getTangentForOffset(from + (to - from) * t);
      if (tan == null) continue;
      final ang = math.atan2(tan.vector.dy, tan.vector.dx) + math.pi / 2;
      left.add(tan.position.translate(math.cos(ang) * w, math.sin(ang) * w));
      right.add(tan.position.translate(-math.cos(ang) * w, -math.sin(ang) * w));
    }
    final p = Path();
    if (left.isEmpty) return p;
    p.moveTo(left.first.dx, left.first.dy);
    for (final o in left.skip(1)) {
      p.lineTo(o.dx, o.dy);
    }
    for (final o in right.reversed) {
      p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }


  // ---- rough ---------------------------------------------------------

  void _paintRough(Canvas canvas, Size size) {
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

    // Sandy speckle: seeded, so the texture is stable across repaints.
    final rng = math.Random(11);
    final dark = Paint()..color = _speckDark.withValues(alpha: 0.22);
    final light = Paint()..color = _speckLight.withValues(alpha: 0.26);
    final count = (size.width * size.height / 900).round();
    for (var i = 0; i < count; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final r = 0.5 + rng.nextDouble() * 1.3;
      canvas.drawCircle(Offset(x, y), r, rng.nextBool() ? dark : light);
    }

    // Bushes: dark olive clumps with a soft shadow, kept in the desert
    // clear of the fairway AND of the right-hand distance-label strip.
    final rng2 = math.Random(5);
    final half = _fairwayHalfPx(size);
    final labelStrip = size.width - 44;
    final bushes = (size.width / 70).round() + 5;
    for (var i = 0; i < bushes; i++) {
      final side = i.isEven ? -1.0 : 1.0;
      final edge = size.width / 2 + side * (half + size.width * 0.05);
      var x = edge + side * rng2.nextDouble() * size.width * 0.08;
      if (x > labelStrip - size.width * 0.04) x = labelStrip - size.width * 0.04;
      if (x < size.width * 0.03) x = size.width * 0.03;
      final y = topPad + rng2.nextDouble() * (size.height - topPad - bottomPad);
      final r = size.width * (0.016 + rng2.nextDouble() * 0.022);
      canvas.drawCircle(
        Offset(x + r * 0.35, y + r * 0.45),
        r * 1.05,
        Paint()..color = Colors.black.withValues(alpha: 0.14),
      );
      canvas.drawCircle(Offset(x, y), r, Paint()..color = _bush);
      canvas.drawCircle(
        Offset(x - r * 0.3, y - r * 0.35),
        r * 0.55,
        Paint()..color = _bushLight.withValues(alpha: 0.5),
      );
    }
  }

  // ---- fairway -------------------------------------------------------

  void _paintFairway(Canvas canvas, Size size) {
    final centerline = _centerline(size);
    final metric = centerline.computeMetrics().first;
    final half = _fairwayHalfPx(size);
    final fringeW = size.width * 0.014;

    // Rounded clearings at both ends: the fairway tapers into an oval
    // collar around the green, and starts from an oval clearing at the tee.
    final green = _greenPoint(size);
    final gw = half * 0.5; // green half-width
    final gd = gw * 0.62; // green half-depth
    final greenTip = gw * 1.35; // fairway-colored collar around the green
    final greenTipF = gw * 1.75; // its fringe
    final tee = _teePoint(size);
    final teeW = half * 0.36; // tee pad half-width
    final teeTip = teeW * 1.6;
    final teeTipF = teeW * 2.1;

    final taperGreen = math.max(half * 0.5, gd * 2.6);
    final taperTee = half * 0.35;
    final mainFrom = math.min(taperTee, metric.length * 0.2);
    final mainTo = math.max(metric.length - taperGreen, metric.length * 0.6);
    final mainPath = metric.extractPath(mainFrom, mainTo);

    void stroke(double width, Color color) {
      canvas.drawPath(
        mainPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.butt
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width
          ..color = color,
      );
    }

    // Fringe layer: stroke, both tapers, both end ovals.
    stroke(half * 2 + fringeW * 2, _fringe);
    canvas.drawPath(
        _taper(metric, mainTo, metric.length, half + fringeW, greenTipF),
        Paint()..color = _fringe);
    canvas.drawPath(
        _taper(metric, 0, mainFrom, teeTipF, half + fringeW),
        Paint()..color = _fringe);
    canvas.drawOval(
      Rect.fromCenter(center: green, width: greenTipF * 2, height: greenTipF * 2),
      Paint()..color = _fringe,
    );
    canvas.drawOval(
      Rect.fromCenter(center: tee, width: teeTipF * 2, height: teeTipF * 2),
      Paint()..color = _fringe,
    );

    // Fairway layer, same structure.
    stroke(half * 2, _fairway);
    canvas.drawPath(
        _taper(metric, mainTo, metric.length, half, greenTip),
        Paint()..color = _fairway);
    canvas.drawPath(
        _taper(metric, 0, mainFrom, teeTip, half), Paint()..color = _fairway);
    canvas.drawOval(
      Rect.fromCenter(center: green, width: greenTip * 2, height: greenTip * 2),
      Paint()..color = _fairway,
    );
    canvas.drawOval(
      Rect.fromCenter(center: tee, width: teeTip * 2, height: teeTip * 2),
      Paint()..color = _fairway,
    );

    // Mowing stripes ACROSS the fairway, masked to the main stroke.
    final ppy = _pxPerYard(size);
    final stripeLen = 12 * ppy;
    canvas.saveLayer(Offset.zero & size, Paint());
    stroke(half * 2, _fairway);
    final stripePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.075)
      ..blendMode = BlendMode.srcIn;
    for (double d = mainFrom; d < mainTo; d += stripeLen * 2) {
      final tan = metric.getTangentForOffset(d + stripeLen / 2);
      if (tan == null) continue;
      final angle = math.atan2(tan.vector.dy, tan.vector.dx);
      canvas.save();
      canvas.translate(tan.position.dx, tan.position.dy);
      canvas.rotate(angle);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: stripeLen,
          height: size.width * 1.6,
        ),
        stripePaint,
      );
      canvas.restore();
    }
    canvas.restore();

    // Distance markers at the unit's step (25 yd / 25 m), labels converted.
    final maxRange = (size.height - topPad - bottomPad) / ppy;
    final markerStep = useMeters ? Units.mToYards(25.0) : 25.0;
    for (double d = markerStep; d <= maxRange; d += markerStep) {
      final y = size.height - bottomPad - d * ppy;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.10)
          ..strokeWidth = 1,
      );
      final label = useMeters ? Units.yardsToM(d).round() : d.round();
      _drawLabel(canvas, '$label', Offset(size.width - 30, y - 15),
          color: const Color(0xFF5B4A30), fontSize: 10);
    }

    // Dashed line along the centerline, from above the tee pad to the
    // front of the green, so it never crosses either.
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    const on = 8.0;
    const off = 7.0;
    final lineFrom = mainFrom + teeTip * 0.2;
    final lineTo = metric.length - gd * 1.5;
    for (double d = lineFrom; d < lineTo; d += on + off) {
      final e = math.min(d + on, lineTo);
      canvas.drawPath(metric.extractPath(d, e), dash);
    }

    // Tee pad: a lighter pill centered in its clearing, with room around.
    final pad = Rect.fromCenter(
      center: tee,
      width: teeW * 2,
      height: teeW * 0.42,
    );
    final rr = RRect.fromRectAndRadius(pad, Radius.circular(teeW * 0.21));
    canvas.drawRRect(rr, Paint()..color = _tee);
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.25),
    );
  }

  // ---- bunkers -------------------------------------------------------

  void _paintBunkers(Canvas canvas, Size size) {
    final b = holeDesign.bunkers;
    if (b == Bunkers.none) return;

    final metric = _centerline(size).computeMetrics().first;
    final half = _fairwayHalfPx(size);
    final rx = size.width * 0.075;
    final ry = size.width * 0.05;

    void place(double along, double sideSign) {
      final tan = metric.getTangentForOffset(metric.length * along);
      if (tan == null) return;
      final ang = math.atan2(tan.vector.dy, tan.vector.dx) + math.pi / 2;
      // Straddle the fairway edge so the pit bites into the fairway.
      final off = half * 0.92;
      final c = tan.position.translate(
        math.cos(ang) * off * sideSign,
        math.sin(ang) * off * sideSign,
      );
      _drawBunker(canvas, c, rx, ry,
          (math.atan2(tan.vector.dy, tan.vector.dx)) * 180 / math.pi);
    }

    if (b == Bunkers.left || b == Bunkers.both) place(0.42, -1);
    if (b == Bunkers.right || b == Bunkers.both) place(0.62, 1);
    if (b == Bunkers.left) place(0.78, -1);
    if (b == Bunkers.right) place(0.80, 1);
    if (b == Bunkers.both) place(0.90, 1);
  }

  /// A bunker pit: sand body with an inner shade and a bright rim.
  void _drawBunker(Canvas canvas, Offset c, double rx, double ry, double angle) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle * math.pi / 180);
    final body = Path()..addOval(Rect.fromCenter(
        center: Offset.zero, width: rx * 2, height: ry * 2));
    final bump = Path()..addOval(Rect.fromCenter(
        center: Offset(rx * 0.55, ry * 0.15),
        width: rx * 1.1,
        height: ry * 1.1));
    final shape = Path.combine(PathOperation.union, body, bump);

    canvas.drawPath(shape, Paint()..color = _sand);
    canvas.save();
    canvas.clipPath(shape);
    // Gentle inner shade toward the lower-right lip of the pit.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(rx * 0.12, ry * 0.22),
        width: rx * 1.9,
        height: ry * 1.9,
      ),
      Paint()..color = _sandShade.withValues(alpha: 0.22),
    );
    canvas.restore();
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = _sandRim,
    );
    canvas.restore();
  }

  // ---- green ---------------------------------------------------------

  void _paintGreen(Canvas canvas, Size size) {
    final center = _greenPoint(size);
    final gw = _fairwayHalfPx(size) * 0.5; // modest oval, not a bullseye
    final gd = gw * 0.62;

    // Fringe collar, then the surface.
    canvas.drawOval(
      Rect.fromCenter(center: center, width: gw * 2 + 12, height: gd * 2 + 12),
      Paint()..color = _fringe,
    );
    final oval = Rect.fromCenter(center: center, width: gw * 2, height: gd * 2);
    canvas.drawOval(oval, Paint()..color = _greenSurface);

    // Flagstick + flag + cup.
    final stickTop = center.translate(0, -26);
    canvas.drawLine(
      center,
      stickTop,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..strokeWidth = 1.8,
    );
    canvas.drawPath(
      Path()
        ..moveTo(stickTop.dx, stickTop.dy)
        ..lineTo(stickTop.dx + 12, stickTop.dy + 3.5)
        ..lineTo(stickTop.dx, stickTop.dy + 7)
        ..close(),
      Paint()..color = AppColors.tracer,
    );
    canvas.drawCircle(
      center,
      2.4,
      Paint()..color = Colors.black.withValues(alpha: 0.6),
    );
  }

  // ---- shot dots -----------------------------------------------------

  void _paintMarkers(Canvas canvas, Size size) {
    final n = shots.length;
    for (var i = 0; i < n; i++) {
      final shot = shots[i]; // newest first
      final offline = shot.modeledOfflineYards ?? 0;
      final center = _toCanvas(Offset(offline, shot.carryYards), size);

      final recency = n <= 1 ? 1.0 : 1 - (i / (n - 1)) * 0.55;
      Color color;
      if (allMode) {
        color = clubColors[shot.clubId] ?? AppColors.accent;
      } else {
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
          ..color = Colors.white.withValues(alpha: 0.5),
      );
    }
  }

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
    final rx = stats.lateralRadius * ppy;
    final ry = math.max(stats.carryStdDev, 3.0) * ppy;

    final oval =
        Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
    canvas.drawOval(
      oval,
      Paint()..color = AppColors.accent.withValues(alpha: 0.15),
    );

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
          fontWeight: FontWeight.w700,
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
