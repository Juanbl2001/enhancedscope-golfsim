// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// JB GOLF lockup. The ball is a pre-rendered asset (identical to the
/// launcher icon: one source of truth), the wordmark is bundled Inter.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 28, this.compact = false});

  /// Height of the logo in logical pixels.
  final double size;

  /// Ball only. Used when the header is narrow.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final onDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      label: 'JB Golf',
      child: SizedBox(
        height: size,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Image.asset(
              'assets/jb_ball.png',
              width: size,
              height: size,
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
            ),
            if (!compact) ...[
              SizedBox(width: size * 0.26),
              Text(
                'JB GOLF',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontVariations: const [FontVariation('wght', 760)],
                  color: onDark
                      ? AppColors.textPrimary
                      : const Color(0xFF232819),
                  fontSize: size * 0.32,
                  letterSpacing: size * 0.115,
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
