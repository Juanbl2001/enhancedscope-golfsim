// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// One big metric tile: label on top, big rounded number, small unit and
/// (optionally) a delta line vs the previous shot.
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    this.deltaText,
    this.deltaColor,
    this.valueColor,
  });

  final String label;
  final String value;
  final String unit;
  final String? deltaText;
  final Color? deltaColor;
  /// Falls back to the palette's primary text color.
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          if (value.isEmpty)
            const SizedBox(height: 26)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    height: 1.0,
                    color: valueColor ?? colors.textPrimary,
                  ),
                ),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(
                    unit,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          if (deltaText != null) ...[
            const SizedBox(height: 2),
            Text(
              deltaText!,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: deltaColor ?? colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
