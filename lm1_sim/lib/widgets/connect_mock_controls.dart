// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../state/sim_state.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';

/// Mock-only controls: fire a test shot with the selected club, and pick
/// which club test shots use. Shown on the Connect screen while the active
/// source is the mock (hidden once a real BleShotSource is live).
class ConnectMockControls extends StatelessWidget {
  const ConnectMockControls({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SimStateScope.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(LucideIcons.circleDot,
                    size: 18, color: AppColors.accent),
                SizedBox(width: 8),
                Text('Mock controls',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Spacer(),
                _MockChip(),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                ),
                onPressed: () => state.hitShot(),
                icon: const Icon(LucideIcons.play),
                label: const Text('Fire test shot'),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Club for test shots',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.stroke),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: state.selectedClub.id,
                  isExpanded: true,
                  dropdownColor: AppColors.surfaceHigh,
                  icon: const Icon(LucideIcons.chevronDown,
                      color: AppColors.textSecondary),
                  items: [
                    for (final profile in state.clubs)
                      DropdownMenuItem(
                        value: profile.id,
                        child: Text(
                          '${profile.label} · ~${Units.dist(profile.carryYards, state.useMeters, suffixYd: ' yds', suffixM: ' m')}',
                        ),
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) state.selectClub(id);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MockChip extends StatelessWidget {
  const _MockChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.accentDim),
      ),
      child: const Text(
        'MOCK SOURCE',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: AppColors.accent,
        ),
      ),
    );
  }
}
