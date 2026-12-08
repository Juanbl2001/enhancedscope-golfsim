import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/shot.dart';
import '../theme/app_theme.dart';

/// Carry-trend scatter/line chart (CustomPainter, no chart packages).
/// X = chronological shot number, Y = carry yards; dashed lime avg line;
/// dots colored by deviation from the average (good/warn/bad).
class CarryTrendChart extends StatelessWidget {
  const CarryTrendChart({super.key, required this.shots});

  /// Chronological shots (oldest first).
  final List<Shot> shots;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 2),
            child: Text(
              'CARRY TREND',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 180,
            width: double.infinity,
            child: CustomPaint(
              painter: _CarryTrendPainter(
                carries: shots.map((s) => s.carryYards).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarryTrendPainter extends CustomPainter {
  _CarryTrendPainter({required this.carries});

  final List<double> carries;

  static const _pad = 12.0;
  static const _leftAxisWidth = 30.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (carries.isEmpty) return;
    final chartRect = Rect.fromLTWH(
      _leftAxisWidth,
      _pad,
      size.width - _leftAxisWidth - 4,
      size.height - _pad * 2,
    );
    if (chartRect.width <= 0 || chartRect.height <= 0) return;

    final avg =
        carries.reduce((a, b) => a + b) / carries.length;
    final maxC = carries.reduce(math.max);
    final minC = carries.reduce(math.min);
    // Pad the y range around the data (and always include avg).
    var lo = math.min(minC, avg);
    var hi = math.max(maxC, avg);
    final span = (hi - lo).abs();
    lo -= span * 0.15 + 1;
    hi += span * 0.15 + 1;

    Offset pt(double carry, int i) => Offset(
          chartRect.left +
              (carries.length == 1
                  ? chartRect.width / 2
                  : chartRect.width * i / (carries.length - 1)),
          chartRect.bottom - (carry - lo) / (hi - lo) * chartRect.height,
        );

    // Horizontal grid + y labels.
    const gridRows = 4;
    const axisStyle = TextStyle(
      color: AppColors.textSecondary,
      fontSize: 9,
    );
    for (var r = 0; r <= gridRows; r++) {
      final t = r / gridRows;
      final y = chartRect.bottom - t * chartRect.height;
      final value = lo + t * (hi - lo);
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        Paint()
          ..color = AppColors.stroke
          ..strokeWidth = 1,
      );
      _text(
        canvas,
        value.round().toString(),
        Offset(0, y - 6),
        axisStyle,
        width: _leftAxisWidth - 4,
      );
    }

    // Dashed average line in accent lime.
    final avgY = pt(avg, 0).dy;
    final dash = Paint()
      ..color = AppColors.accent
      ..strokeWidth = 1.4;
    const dashLen = 6.0;
    const gap = 5.0;
    var x = chartRect.left;
    while (x < chartRect.right) {
      canvas.drawLine(
        Offset(x, avgY),
        Offset(math.min(x + dashLen, chartRect.right), avgY),
        dash,
      );
      x += dashLen + gap;
    }

    // Line through the dots.
    if (carries.length > 1) {
      final path = Path()
        ..moveTo(pt(carries.first, 0).dx, pt(carries.first, 0).dy);
      for (var i = 1; i < carries.length; i++) {
        final p = pt(carries[i], i);
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.accent.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // Dots colored by deviation from avg.
    for (var i = 0; i < carries.length; i++) {
      final dev = (carries[i] - avg).abs();
      final color = dev <= 5
          ? AppColors.good
          : dev <= 12
              ? AppColors.warn
              : AppColors.bad;
      canvas.drawCircle(
        pt(carries[i], i),
        3.4,
        Paint()..color = color,
      );
      canvas.drawCircle(
        pt(carries[i], i),
        3.4,
        Paint()
          ..color = AppColors.surface
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    // X labels: first and last shot numbers.
    _text(canvas, '1', Offset(chartRect.left, chartRect.bottom + 4), axisStyle);
    if (carries.length > 1) {
      _text(
        canvas,
        '${carries.length}',
        Offset(chartRect.right - 12, chartRect.bottom + 4),
        axisStyle,
        width: 16,
      );
    }
  }

  void _text(
    Canvas canvas,
    String s,
    Offset at,
    TextStyle style, {
    double width = _leftAxisWidth,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(_CarryTrendPainter oldDelegate) =>
      oldDelegate.carries.length != carries.length;
}
