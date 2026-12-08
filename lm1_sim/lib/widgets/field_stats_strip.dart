// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/shot.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';

/// Compact stats strip under the landing map for the current selection
/// (selected club, or the whole session in ALL mode).
class FieldStatsStrip extends StatelessWidget {
  const FieldStatsStrip({super.key, required this.stats, this.useMeters = false});

  final ShotStats stats;

  /// Distances display in meters when on; stats stay in yards internally.
  final bool useMeters;

  @override
  Widget build(BuildContext context) {
    final hasShots = stats.count > 0;
    final unitLong = useMeters ? 'm' : 'yds';
    final offline = stats.avgOfflineYards;
    final offlineText = hasShots
        ? '${Units.dist(offline.abs(), useMeters, digits: 1)} '
            '$unitLong ${offline >= 0 ? 'R' : 'L'}'
        : '';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.stroke),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      child: Row(
        children: [
          _cell(
              'AVG CARRY',
              hasShots
                  ? Units.dist(stats.avgCarryYards, useMeters,
                      suffixYd: ' y', suffixM: ' m')
                  : ''),
          _cell(
              'BEST',
              hasShots
                  ? Units.dist(stats.bestCarryYards, useMeters,
                      suffixYd: ' y', suffixM: ' m')
                  : ''),
          _cell('OFFLINE', offlineText),
          _cell(
              'DISPERSION',
              hasShots
                  ? '±${Units.dist(stats.offlineStdDev, useMeters, digits: 1)} $unitLong'
                  : ''),
          _cell('SHOTS', '${stats.count}', last: true),
        ],
      ),
    );
  }

  Widget _cell(String label, String value, {bool last = false}) {
    return Expanded(
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                value.isEmpty
                    ? const SizedBox(height: 16)
                    : Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
          if (!last)
            Container(
              width: 1,
              height: 26,
              color: AppColors.stroke,
            ),
        ],
      ),
    );
  }
}
