// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// OpenGolf lockup. The ball is a pre-rendered asset (identical to the
/// launcher icon: one source of truth), the wordmark is bundled Poppins
/// ExtraBold (SIL OFL).
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 28, this.compact = false});

  /// Height of the logo in logical pixels.
  final double size;

  /// Ball only. Used when the header is narrow.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final onDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      label: 'OpenGolf',
      child: SizedBox(
        height: size,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Image.asset(
              'assets/ball.png',
              width: size,
              height: size,
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
            ),
            if (!compact) ...[
              SizedBox(width: size * 0.26),
              Text(
                'OPENGOLF',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  color: onDark
                      ? colors.textPrimary
                      : const Color(0xFF232819),
                  fontSize: size * 0.30,
                  letterSpacing: size * 0.06,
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
