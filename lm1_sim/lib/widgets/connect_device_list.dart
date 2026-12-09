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
    final colors = context.colors;
    return  Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.radar, size: 18, color: colors.accent),
                const SizedBox(width: 8),
                const Text('Device scanning',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                Text(
                  'Phase 1 · simulated',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const _MockDeviceRow(),
            const SizedBox(height: 8),
            const _PlaceholderRow('LM1-XXXX (real device)'),
            const SizedBox(height: 8),
            const _PlaceholderRow('LM1-ACTIVE (real device)'),
            const SizedBox(height: 16),
            Text(
              'This list is a preview. A real LM1 is not paired yet. '
              'When pairing is added, devices show up here as rows you can select.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: colors.textSecondary,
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
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.accentDim),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.radio, size: 18, color: colors.accent),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('LM1 (mock)',
                style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: colors.accentDim,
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
          Icon(LucideIcons.checkCircle,
              size: 18, color: colors.good),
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
    final colors = context.colors;
    // Dimmed on dark. On white the same dimming makes the row unreadable,
    // so the text keeps (nearly) full strength there.
    final dim = colors.isDark ? 0.7 : 1.0;
    final faint = colors.isDark ? 0.5 : 0.85;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.stroke),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.bluetoothOff,
              size: 18, color: colors.textSecondary.withValues(alpha: faint)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No real device yet',
              style: TextStyle(
                color: colors.textSecondary.withValues(alpha: dim),
                fontSize: 13,
              ),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: colors.textSecondary.withValues(alpha: faint),
            ),
          ),
        ],
      ),
    );
  }
}
