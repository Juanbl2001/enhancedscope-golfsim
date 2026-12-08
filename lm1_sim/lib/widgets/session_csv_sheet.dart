// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';

import '../models/shot.dart';
import '../theme/app_theme.dart';

/// Builds the in-memory session CSV and shows it in a bottom sheet with a
/// Copy-to-clipboard button (no path_provider dependency).
String buildSessionCsv(List<Shot> shots) {
  final b = StringBuffer(
    'shot_number,club,timestamp,ball_speed_mph,club_speed_mph,smash_factor,'
    'carry_yards,total_yards,launch_angle_deg,apex_feet,spin_rpm,offline_yards\n',
  );
  // Chronological order: stored list is newest-first.
  for (var i = 0; i < shots.length; i++) {
    final s = shots[shots.length - 1 - i];
    String n(double? v) => v?.toStringAsFixed(1) ?? '';
    b.writeln(
      '${i + 1},${s.clubLabel},${s.timestamp.toIso8601String()},'
      '${s.ballSpeedMph.toStringAsFixed(1)},${s.clubSpeedMph.toStringAsFixed(1)},'
      '${s.smashFactor.toStringAsFixed(3)},${s.carryYards.toStringAsFixed(1)},'
      '${s.totalYards.toStringAsFixed(1)},${n(s.modeledLaunchAngleDeg)},'
      '${n(s.modeledApexFeet)},${n(s.modeledSpinRpm)},${n(s.modeledOfflineYards)}',
    );
  }
  return b.toString();
}

void showSessionCsvSheet(BuildContext context, List<Shot> shots) {
  final csv = buildSessionCsv(shots);
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      side: BorderSide(color: AppColors.stroke),
    ),
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'SESSION CSV',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(LucideIcons.x,
                      color: AppColors.textSecondary, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.stroke),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    csv,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 11,
                      height: 1.5,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: csv));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: AppColors.surfaceHigh,
                        content: Text(
                          'CSV copied to clipboard',
                          style: TextStyle(color: AppColors.textPrimary),
                        ),
                      ),
                    );
                  }
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                ),
                icon: const Icon(LucideIcons.copy),
                label: const Text('Copy to clipboard'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
