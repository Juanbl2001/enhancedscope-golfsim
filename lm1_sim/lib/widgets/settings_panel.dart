// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../state/sim_state.dart';
import '../theme/app_theme.dart';

/// Settings panel. Distance units are wired (persisted via SimState);
/// metric visibility stays disabled until it is wired into the screens.
class SettingsPanel extends StatelessWidget {
  const SettingsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // SimStateScope is an InheritedNotifier, so this rebuilds whenever the
    // state notifies (e.g. the unit toggle).
    final state = SimStateScope.of(context);
    final useMeters = state.useMeters;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.slidersHorizontal, size: 18, color: colors.accent),
                const SizedBox(width: 8),
                const Text('Settings',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                Text(
                  'v0.1.0',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _SwitchRow(
              title: 'Distance units',
              subtitle: useMeters
                  ? 'Distances shown in meters'
                  : 'Distances shown in yards',
              trailing: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Yards')),
                  ButtonSegment(value: true, label: Text('Meters')),
                ],
                selected: {useMeters},
                onSelectionChanged: (selection) {
                  state.setUseMeters(selection.first);
                },
              ),
            ),
             _SwitchRow(
              title: 'Show modeled metrics',
              subtitle: 'Always shown for now',
              trailing: Switch(
                value: true,
                onChanged: null,
                activeThumbColor: colors.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }
}
