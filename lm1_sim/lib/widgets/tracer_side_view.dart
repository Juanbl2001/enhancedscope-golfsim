import 'dart:math' as math;
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/shot.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';
import '../trajectory/ball_flight.dart';

/// SIDE view of the shot: the classic vertical tracer arc.
///
/// Ground line + distance ticks every 25 yds, glowing orange tracer with a
/// darker core, dots at origin / apex / landing, and a moving ball dot at
/// the leading edge while [progress] animates 0 → 1.
class TracerSideView extends StatelessWidget {
  const TracerSideView({
    super.key,
    required this.shot,
    required this.progress,
    this.useMeters = false,
  });

  final Shot shot;

  /// Animation progress 0..1 (already eased by the caller).
  final double progress;

  /// Labels convert to meters when on; geometry stays in yards.
  final bool useMeters;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SidePainter(shot, progress, useMeters),
      child: const SizedBox.expand(),
    );
  }
}

class _SidePainter extends CustomPainter {
  _SidePainter(this.shot, this.progress, this.useMeters);

  final Shot shot;
  final double progress;

  /// Labels convert to meters when on; geometry stays in yards.
  final bool useMeters;

  static const _coreColor = Color(0xFFB4530C); // darker tracer core

  @override
  void paint(Canvas canvas, Size size) {
    final launch = shot.modeledLaunchAngleDeg ?? fallbackLaunchAngleDeg;
    final apexFt = shot.modeledApexFeet ?? estimateApexFeet(shot.carryYards);

    final traj = sideViewTrajectory(
      launchDeg: launch,
      apexFeet: apexFt,
      carryYards: shot.carryYards,
      totalYards: shot.totalYards,
    );

    // --- Layout: leave room for tick labels under the ground line. ---
    const padL = 14.0, padR = 14.0, padT = 12.0, groundPad = 22.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - groundPad;

    final maxX = (shot.totalYards + 10).clamp(50.0, 400.0);
    final maxY = math.max(apexFt / 3 * 1.25, 5.0); // yards, headroom above apex

    Offset toCanvas(Offset p) => Offset(
          padL + p.dx / maxX * plotW,
          size.height - groundPad - p.dy / maxY * plotH,
        );

    _paintGround(canvas, size, padL, padR, plotW, maxX);

    final leading = leadingEdge(traj, progress);

    // Ghost of the full path, very faint, so the arc is readable before the
    // tracer reaches it.
    final ghost = Path()..moveTo(toCanvas(traj.first).dx, toCanvas(traj.first).dy);
    for (final p in traj.skip(1)) {
      ghost.lineTo(toCanvas(p).dx, toCanvas(p).dy);
    }
    canvas.drawPath(
      ghost,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.tracer.withValues(alpha: 0.10),
    );

    if (leading != null) {
      final path = Path()
        ..moveTo(toCanvas(traj.first).dx, toCanvas(traj.first).dy);
      for (final p in leading.drawn.skip(1)) {
        path.lineTo(toCanvas(p).dx, toCanvas(p).dy);
      }

      // Outer glow, mid tracer, darker core.
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = AppColors.tracer.withValues(alpha: 0.30)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..color = AppColors.tracer,
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round
          ..color = _coreColor,
      );

      // Moving ball at the leading edge.
      final ball = toCanvas(leading.ball);
      canvas.drawCircle(
        ball,
        7,
        Paint()
          ..color = AppColors.tracer.withValues(alpha: 0.35)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4),
      );
      canvas.drawCircle(ball, 3.6, Paint()..color = AppColors.textPrimary);
    }

    // Landmarks: origin, apex, landing (dots appear as the tracer reaches
    // them; landing appears once progress is essentially complete).
    _dot(canvas, toCanvas(traj.first), 2.5, AppColors.textSecondary);
    final apex = traj.reduce((a, b) => b.dy > a.dy ? b : a);
    if (progress > 0.45) {
      _dot(canvas, toCanvas(apex), 3.5, AppColors.tracer);
      _label(canvas, toCanvas(apex) + const Offset(8, -6),
          useMeters ? '${(apexFt * 0.3048).round()} m' : '${apexFt.round()} ft');
    }
    final landing = toCanvas(Offset(shot.carryYards, 0));
    if (progress > 0.97) {
      _dot(canvas, landing, 4, AppColors.accent);
      _label(
          canvas,
          landing + const Offset(8, 4),
          Units.dist(shot.carryYards, useMeters,
              suffixYd: ' y', suffixM: ' m'));
    }
  }

  void _paintGround(
      Canvas canvas, Size size, double padL, double padR, double plotW,
      double maxX) {
    final groundY = size.height - 22;
    final line = Paint()
      ..strokeWidth = 1.2
      ..color = AppColors.stroke;
    canvas.drawLine(Offset(padL, groundY), Offset(size.width - padR, groundY), line);

    final tick = TextPainter(
      textDirection: TextDirection.ltr,
    );

    // Distance ticks: 25 yd steps, or 25 m steps (labels converted) when
    // meters is on. Geometry stays in yards.
    final majorEvery = useMeters ? Units.mToYards(100.0) : 100.0;
    final tickStep = useMeters ? Units.mToYards(25.0) : 25.0;
    var tickIndex = 0;
    for (double yd = tickStep; yd <= maxX; yd += tickStep, tickIndex++) {
      final x = padL + yd / maxX * plotW;
      // Every 4th tick is major: 100 yd / 100 m.
      final isMajor = tickIndex % 4 == 3;
      canvas.drawLine(
        Offset(x, groundY - (isMajor ? 6 : 3)),
        Offset(x, groundY),
        line,
      );
      final label =
          useMeters ? Units.yardsToM(yd).round() : yd.round();
      tick.text = TextSpan(
        text: '$label',
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 8.5,
          fontWeight: FontWeight.w600,
        ),
      );
      tick.layout();
      tick.paint(canvas, Offset(x - tick.width / 2, groundY + 4));
    }

    // Faint vertical guides at major ticks.
    final guide = Paint()
      ..strokeWidth = 0.6
      ..color = AppColors.stroke.withValues(alpha: 0.35);
    for (double yd = majorEvery; yd <= maxX; yd += majorEvery) {
      final x = padL + yd / maxX * plotW;
      canvas.drawLine(Offset(x, 12), Offset(x, groundY), guide);
    }
  }

  void _dot(Canvas canvas, Offset c, double r, Color color) {
    canvas.drawCircle(
      c,
      r + 2.5,
      Paint()
        ..color = color.withValues(alpha: 0.30)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3),
    );
    canvas.drawCircle(c, r, Paint()..color = color);
  }

  void _label(Canvas canvas, Offset at, String text) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(_SidePainter old) =>
      old.shot.id != shot.id ||
      old.progress != progress ||
      old.useMeters != useMeters;
}
