// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// JB GOLF lockup.
///
/// The mark is a drawn monogram, not system type in a rounded square.
/// Strokes are even, caps match, and the coin stays readable at 28px.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 28, this.compact = false});

  /// Height of the logo in logical pixels.
  final double size;

  /// Badge only. Used when the header is narrow.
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
              painter: const _MonogramPainter(),
            ),
            if (!compact) ...[
              SizedBox(width: size * 0.34),
              Text(
                'GOLF',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: size * 0.40,
                  fontWeight: FontWeight.w600,
                  letterSpacing: size * 0.18,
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

/// Circular coin with a geometric JB ligature.
///
/// Drawn in a 64px box and scaled by the canvas, so the same paths stay
/// sharp at header size and at a larger splash size.
class _MonogramPainter extends CustomPainter {
  const _MonogramPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64;
    canvas.scale(s);

    final fill = Paint()..color = AppColors.surfaceHigh;
    final ring = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    final ink = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawCircle(const Offset(32, 32), 29.2, fill);
    canvas.drawCircle(const Offset(32, 32), 29.2, ring);

    // J has no top bar. A bar at this size reads as a T.
    // The hook turns left, away from the B, and stays inside the ring.
    final j = Path()
      ..moveTo(23.5, 16.5)
      ..lineTo(23.5, 36)
      ..quadraticBezierTo(23.5, 46.5, 13.5, 46.5);
    canvas.drawPath(j, ink);

    // B: one spine, two open bowls. Counters stay open so it does not
    // collapse into a blob at 28px.
    final b = Path()
      ..moveTo(35.5, 16.5)
      ..lineTo(35.5, 47.5)
      ..moveTo(35.5, 18)
      ..lineTo(42, 18)
      ..cubicTo(50.5, 18, 50.5, 31, 41.5, 31.4)
      ..lineTo(35.5, 31.4)
      ..moveTo(35.5, 31.4)
      ..lineTo(43, 31.4)
      ..cubicTo(52, 32, 52, 46, 42, 46)
      ..lineTo(35.5, 46);
    canvas.drawPath(b, ink);
  }

  @override
  bool shouldRepaint(covariant _MonogramPainter oldDelegate) => false;
}
