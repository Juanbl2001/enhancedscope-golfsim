// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// JB GOLF lockup: a soft ivory golf ball with subtle dimples, the JB
/// monogram embossed in dark green, and (when there is room) the GOLF
/// wordmark. No ring, no chevron, no border.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 28, this.compact = false});

  /// Height of the logo in logical pixels.
  final double size;

  /// Ball only. Used when the header is narrow.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'JB Golf',
      child: SizedBox(
        height: size,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CustomPaint(
              size: Size.square(size),
              painter: const _GolfBallPainter(),
            ),
            if (!compact) ...[
              SizedBox(width: size * 0.30),
              Text(
                'JB GOLF',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: size * 0.36,
                  fontWeight: FontWeight.w700,
                  letterSpacing: size * 0.10,
                  height: 1.0,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Ivory golf ball with a soft dimple pattern and the JB monogram.
/// Drawn in a 64px box and scaled by the canvas.
class _GolfBallPainter extends CustomPainter {
  const _GolfBallPainter();

  static const ball = Color(0xFFF5F4EC); // ivory
  static const ballShade = Color(0xFFD9D8C8); // dimple outline
  static const ink = Color(0xFF2A331F); // dark green letters

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64;
    canvas.scale(s);

    const c = Offset(32, 32);
    const r = 30.0;

    // Ball body.
    final fill = Paint()..color = ball;
    canvas.drawCircle(c, r, fill);

    // Very soft top-left light, bottom-right shade ring for roundness.
    final shade = Paint()
      ..color = ballShade.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r - 2.6),
      -0.05,
      2.6,
      false,
      shade,
    );

    // Dimples: a loose ring of small circles around the monogram, plus a
    // few nearer the rim. Subtle outline, no fill.
    final dimple = Paint()
      ..color = ballShade.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    void dimpleAt(double x, double y, double rad) {
      canvas.drawCircle(Offset(x, y), rad, dimple);
    }

    for (final (x, y, rad) in const [
      (13.5, 22.0, 2.4), (11.5, 33.0, 2.2), (15.5, 44.0, 2.4),
      (24.5, 51.5, 2.4), (40.0, 52.0, 2.4), (49.5, 45.0, 2.2),
      (52.5, 33.5, 2.4), (49.0, 22.0, 2.2), (39.5, 14.0, 2.4),
      (24.5, 12.5, 2.2),
    ]) {
      dimpleAt(x, y, rad);
    }

    // JB monogram, dark green, even strokes.
    final p = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // J: stem + left hook, no top bar.
    final j = Path()
      ..moveTo(23.5, 19.0)
      ..lineTo(23.5, 36.0)
      ..quadraticBezierTo(23.5, 46.0, 14.5, 46.0);
    canvas.drawPath(j, p);

    // B: spine + two open bowls.
    final b = Path()
      ..moveTo(35.5, 18.0)
      ..lineTo(35.5, 47.5)
      ..moveTo(35.5, 19.5)
      ..lineTo(41.8, 19.5)
      ..cubicTo(50.0, 19.5, 50.0, 31.6, 41.2, 32.0)
      ..lineTo(35.5, 32.0)
      ..moveTo(35.5, 32.0)
      ..lineTo(42.6, 32.0)
      ..cubicTo(51.2, 32.6, 51.2, 46.2, 41.6, 46.2)
      ..lineTo(35.5, 46.2);
    canvas.drawPath(b, p);
  }

  @override
  bool shouldRepaint(covariant _GolfBallPainter oldDelegate) => false;
}
