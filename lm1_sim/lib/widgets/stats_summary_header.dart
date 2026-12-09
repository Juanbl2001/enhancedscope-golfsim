// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/shot.dart';
import '../state/sim_state.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';

/// Overall session summary strip: shots, avg carry, best carry, avg smash,
/// carry dispersion. Trackman-style metric tiles on a surface card.
class StatsSummaryHeader extends StatelessWidget {
  const StatsSummaryHeader({super.key, required this.stats});

  final ShotStats stats;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final useMeters = SimStateScope.of(context).useMeters;
    final unitLong = useMeters ? 'm' : 'yd';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'SESSION SUMMARY',
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.accentDim.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${stats.count} SHOTS',
                  style: TextStyle(
                    color: colors.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _tile(colors, 'Avg Carry',
                  Units.dist(stats.avgCarryYards, useMeters, suffixYd: ' yd')),
              _tile(colors, 'Best',
                  Units.dist(stats.bestCarryYards, useMeters, suffixYd: ' yd')),
              _tile(colors, 'Avg Smash', stats.avgSmash.toStringAsFixed(2)),
              _tile(colors, 'Dispersion',
                  '±${Units.value(stats.carryStdDev, useMeters, digits: 1)} ${Units.unitLabel(useMeters)}'),
            ],
          ),
          if (stats.count > 0) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                _tile(
                colors,
                  'Avg Offline',
                  '${Units.value(stats.avgOfflineYards.abs(), useMeters, digits: 1)} $unitLong '
                      '${stats.avgOfflineYards > 0.05 ? 'R' : stats.avgOfflineYards < -0.05 ? 'L' : ''}'
                      .trim(),
                ),
                _tile(colors, 'Lateral ±1σ',
                    Units.dist(stats.lateralRadius, useMeters, suffixYd: ' yd')),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _tile(AppPalette colors, String label, String value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
      );
}
