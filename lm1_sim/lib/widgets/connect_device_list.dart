// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';

/// "Device scanning" section. Phase 1 shows a static illustrative list: the
/// mock LM1 entry plus grayed-out placeholders. When the physical LM1 is
/// sniffed with nRF Connect over Christmas, its service/characteristic UUIDs
/// get plugged into a `BleShotSource implements ShotSource` and the real
/// device rows become tappable — the UI contract stays the same.
class ConnectDeviceList extends StatelessWidget {
  const ConnectDeviceList({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.radar, size: 18, color: AppColors.accent),
                SizedBox(width: 8),
                Text('Device scanning',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Spacer(),
                Text(
                  'Phase 1 · simulated',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
            _MockDeviceRow(),
            SizedBox(height: 8),
            _PlaceholderRow('LM1-XXXX (real device)'),
            SizedBox(height: 8),
            _PlaceholderRow('LM1-ACTIVE (real device)'),
            SizedBox(height: 16),
            Text(
              'This list is a preview. A real LM1 is not paired yet. '
              'When pairing is added, devices show up here as rows you can select.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MockDeviceRow extends StatelessWidget {
  const _MockDeviceRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.accentDim),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.radio, size: 18, color: AppColors.accent),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('LM1 (mock)',
                style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.accentDim,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'MOCK',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Colors.black,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Icon(LucideIcons.checkCircle,
              size: 18, color: AppColors.good),
        ],
      ),
    );
  }
}

class _PlaceholderRow extends StatelessWidget {
  const _PlaceholderRow(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.bluetoothOff,
              size: 18, color: AppColors.textSecondary.withValues(alpha: 0.5)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No real device yet',
              style: TextStyle(
                color: AppColors.textSecondary.withValues(alpha: 0.7),
                fontSize: 13,
              ),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}
