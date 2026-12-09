import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/shot.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';
import '../trajectory/ball_flight.dart';

/// TOP view of the shot: overhead range view.
///
/// A target fairway strip with the tee at the bottom, distance rings every
/// 50 yds, and the shot drawn as a curved glowing tracer deviating
/// left/right by the modeled offline distance, ending in a landing dot with
/// a carry label.
class TracerTopView extends StatelessWidget {
  const TracerTopView({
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
    final colors = context.colors;
    return CustomPaint(
      painter: _TopPainter(shot, progress, useMeters, colors),
      child: const SizedBox.expand(),
    );
  }
}

class _TopPainter extends CustomPainter {
  _TopPainter(this.shot, this.progress, this.useMeters, this.colors);

  /// Theme palette, supplied by the widget.
  final AppPalette colors;

  final Shot shot;
  final double progress;

  /// Labels convert to meters when on; geometry stays in yards.
  final bool useMeters;

  static const _coreColor = Color(0xFFB4530C);

  @override
  void paint(Canvas canvas, Size size) {
    const padV = 14.0;
    final plotH = size.height - padV * 2;

    // Vertical scale: round the range up to a multiple of the unit's step
    // (50 yd, or 50 m ≈ 54.7 yd when labels are meters).
    final ringStep = useMeters ? Units.mToYards(50.0) : 50.0;
    final rangeMax =
        ((shot.totalYards + 12) / ringStep).ceil().toDouble() * ringStep;
    final yardToPx = plotH / rangeMax;

    // --- Fairway strip, centered horizontally. ---
    final halfStrip = (size.width * 0.30).clamp(40.0, 90.0);
    final cx = size.width / 2;
    final stripRect = Rect.fromLTRB(cx - halfStrip, padV, cx + halfStrip,
        size.height - padV);
    final rrect = RRect.fromRectAndRadius(
        stripRect, const Radius.circular(10));

    canvas.drawRRect(rrect, Paint()..color = colors.surfaceHigh);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.stroke,
    );

    // Target line down the middle (dashed).
    final dash = Paint()
      ..strokeWidth = 1
      ..color = colors.stroke.withValues(alpha: 0.9);
    for (double y = stripRect.top; y < stripRect.bottom; y += 10) {
      canvas.drawLine(Offset(cx, y), Offset(cx, y + 5), dash);
    }

    // Distance rings at the unit's step, labels converted.
    final tick = TextPainter(textDirection: TextDirection.ltr);
    for (double yd = ringStep; yd <= rangeMax; yd += ringStep) {
      final y = stripRect.bottom - yd * yardToPx;
      canvas.drawLine(
        Offset(stripRect.left, y),
        Offset(stripRect.right, y),
        Paint()
          ..strokeWidth = 0.8
          ..color = colors.stroke.withValues(alpha: 0.7),
      );
      final label = useMeters ? Units.yardsToM(yd).round() : yd.round();
      tick.text = TextSpan(
        text: '$label',
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: 8.5,
          fontWeight: FontWeight.w600,
        ),
      );
      tick.layout();
      tick.paint(
          canvas, Offset(stripRect.left - tick.width - 5, y - tick.height / 2));
    }

    // --- Shot tracer. ---
    final traj = topViewTrajectory(
      carryYards: shot.carryYards,
      totalYards: shot.totalYards,
      offlineYards: shot.modeledOfflineYards ?? 0,
    );

    Offset toCanvas(Offset p) => Offset(
          cx + p.dy * yardToPx, // lateral offset scaled by the same factor
          stripRect.bottom - p.dx * yardToPx,
        );

    // Faint ghost of the full path.
    final ghost = Path()..moveTo(toCanvas(traj.first).dx, toCanvas(traj.first).dy);
    for (final p in traj.skip(1)) {
      ghost.lineTo(toCanvas(p).dx, toCanvas(p).dy);
    }
    canvas.drawPath(
      ghost,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.tracer.withValues(alpha: 0.10),
    );

    final leading = leadingEdge(traj, progress);
    if (leading != null) {
      final path = Path()
        ..moveTo(toCanvas(traj.first).dx, toCanvas(traj.first).dy);
      for (final p in leading.drawn.skip(1)) {
        path.lineTo(toCanvas(p).dx, toCanvas(p).dy);
      }

      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = colors.tracer.withValues(alpha: 0.30)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..color = colors.tracer,
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round
          ..color = _coreColor,
      );

      final ball = toCanvas(leading.ball);
      canvas.drawCircle(
        ball,
        6,
        Paint()
          ..color = colors.tracer.withValues(alpha: 0.35)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4),
      );
      canvas.drawCircle(ball, 3.2, Paint()..color = colors.textPrimary);
    }

    // Tee marker at the bottom center.
    canvas.drawCircle(Offset(cx, stripRect.bottom - 2), 3,
        Paint()..color = colors.textSecondary);

    // Landing dot + carry label once the tracer has essentially arrived.
    if (progress > 0.97) {
      final landing = toCanvas(Offset(shot.carryYards,
          shot.modeledOfflineYards ?? 0));
      canvas.drawCircle(
        landing,
        6,
        Paint()
          ..color = colors.accent.withValues(alpha: 0.30)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3),
      );
      canvas.drawCircle(landing, 3.5, Paint()..color = colors.accent);

      final tp = TextPainter(
        text: TextSpan(
          text: Units.dist(shot.carryYards, useMeters),
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final lx = (landing.dx + 8 + tp.width > size.width)
          ? landing.dx - tp.width - 8
          : landing.dx + 8;
      tp.paint(canvas, Offset(lx, landing.dy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_TopPainter old) =>
      old.shot.id != shot.id ||
      old.progress != progress ||
      old.useMeters != useMeters ||
      old.colors != colors;
}
