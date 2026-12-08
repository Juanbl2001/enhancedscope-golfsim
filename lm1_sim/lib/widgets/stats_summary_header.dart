// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/shot.dart';
import '../theme/app_theme.dart';

/// Overall session summary strip: shots, avg carry, best carry, avg smash,
/// carry dispersion. Trackman-style metric tiles on a surface card.
class StatsSummaryHeader extends StatelessWidget {
  const StatsSummaryHeader({super.key, required this.stats});

  final ShotStats stats;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'SESSION SUMMARY',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.accentDim.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${stats.count} SHOTS',
                  style: const TextStyle(
                    color: AppColors.accent,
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
              _tile('Avg Carry', '${metric0(stats.avgCarryYards)} yd'),
              _tile('Best', '${metric0(stats.bestCarryYards)} yd'),
              _tile('Avg Smash', stats.avgSmash.toStringAsFixed(2)),
              _tile('Dispersion', '±${stats.carryStdDev.toStringAsFixed(1)}'),
            ],
          ),
          if (stats.count > 0) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                _tile(
                  'Avg Offline',
                  '${stats.avgOfflineYards.toStringAsFixed(1)} yd ${stats.avgOfflineYards > 0.05 ? 'R' : stats.avgOfflineYards < -0.05 ? 'L' : ''}'
                      .trim(),
                ),
                _tile('Lateral ±1σ', '${metric0(stats.lateralRadius)} yd'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _tile(String label, String value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
      );
}
