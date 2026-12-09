// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../state/sim_state.dart';
import '../theme/app_theme.dart';
import '../widgets/connect_device_list.dart';
import '../widgets/connect_mock_controls.dart';
import '../widgets/connect_status_card.dart';
import '../widgets/settings_panel.dart';

/// Connect tab: connection status + device scanning + mock controls +
/// settings. Structured so Phase 2's real BleShotSource can slot in with no
/// changes here — everything renders from SimState / ShotSource state.
class ConnectScreen extends StatelessWidget {
  const ConnectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _Body();
  }
}

class _Body extends StatelessWidget {
  const _Body();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Depend on SimState so connection/club changes rebuild this screen.
    SimStateScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children:  [
        Text(
          'Connect',
          style: AppType.pageTitle(colors),
        ),
        const SizedBox(height: 12),
        const ConnectStatusCard(),
        const SizedBox(height: 12),
        const ConnectDeviceList(),
        const SizedBox(height: 12),
        const ConnectMockControls(),
        const SizedBox(height: 12),
        const SettingsPanel(),
      ],
    );
  }
}
