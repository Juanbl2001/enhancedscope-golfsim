import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/shot.dart';
import '../state/sim_state.dart';
import '../state/units.dart';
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
    final colors = context.colors;
    final useMeters = SimStateScope.of(context).useMeters;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 14, 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Text(
              'CARRY TREND',
              style: TextStyle(
                color: colors.textSecondary,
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
                useMeters: useMeters,
                colors: colors,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarryTrendPainter extends CustomPainter {
  _CarryTrendPainter({
    required this.carries,
    required this.colors,
    this.useMeters = false,
  });

  final List<double> carries;

  /// Y-axis labels convert to meters when on; data stays in yards.
  final bool useMeters;

  /// Theme palette, supplied by the widget.
  final AppPalette colors;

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

    // Horizontal grid + y labels. In yards: evenly spaced ticks over the
    // data range. In meters: ticks at nice meter intervals, labels converted
    // (gridline positions are still computed from yards).
    final axisStyle = TextStyle(
      color: colors.textSecondary,
      fontSize: 9,
    );
    if (useMeters) {
      final loM = Units.yardsToM(lo);
      final hiM = Units.yardsToM(hi);
      final rawStep = (hiM - loM) / 4;
      final step = _niceStep(rawStep);
      final first = (loM / step).ceil() * step;
      for (double m = first; m <= hiM; m += step) {
        final y = chartRect.bottom -
            (Units.mToYards(m) - lo) / (hi - lo) * chartRect.height;
        canvas.drawLine(
          Offset(chartRect.left, y),
          Offset(chartRect.right, y),
          Paint()
            ..color = colors.stroke
            ..strokeWidth = 1,
        );
        _text(
          canvas,
          '${m.round()}',
          Offset(0, y - 6),
          axisStyle,
          width: _leftAxisWidth - 4,
        );
      }
    } else {
      const gridRows = 4;
      for (var r = 0; r <= gridRows; r++) {
        final t = r / gridRows;
        final y = chartRect.bottom - t * chartRect.height;
        final value = lo + t * (hi - lo);
        canvas.drawLine(
          Offset(chartRect.left, y),
          Offset(chartRect.right, y),
          Paint()
            ..color = colors.stroke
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
    }

    // Dashed average line in accent lime.
    final avgY = pt(avg, 0).dy;
    final dash = Paint()
      ..color = colors.accent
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
          ..color = colors.accent.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // Dots colored by deviation from avg.
    for (var i = 0; i < carries.length; i++) {
      final dev = (carries[i] - avg).abs();
      final color = dev <= 5
          ? colors.good
          : dev <= 12
              ? colors.warn
              : colors.bad;
      canvas.drawCircle(
        pt(carries[i], i),
        3.4,
        Paint()..color = color,
      );
      canvas.drawCircle(
        pt(carries[i], i),
        3.4,
        Paint()
          ..color = colors.surface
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

  /// Picks a "nice" meter step (1/2/5 × 10ⁿ) close to [raw].
  double _niceStep(double raw) {
    if (raw <= 0) return 1;
    final mag = math.pow(10.0, (math.log(raw) / math.ln10).floor()).toDouble();
    for (final mult in [1.0, 2.0, 5.0, 10.0]) {
      if (mult * mag >= raw) return mult * mag;
    }
    return 10 * mag;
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
      oldDelegate.carries.length != carries.length ||
      oldDelegate.useMeters != useMeters ||
      oldDelegate.colors != colors;
}
