import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../shot_source/shot_source.dart';
import '../state/sim_state.dart';
import '../theme/app_theme.dart';

/// Connection card: colored status dot + label, device name, and a
/// Connect/Disconnect button wired to [SimState.connect]/[SimState.disconnect].
class ConnectStatusCard extends StatelessWidget {
  const ConnectStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SimStateScope.of(context);
    final connection = state.connection;
    final connected = connection == LmConnectionState.connected;

    final (dotColor, label, pulsing) = switch (connection) {
      LmConnectionState.disconnected => (AppColors.bad, 'Disconnected', false),
      LmConnectionState.scanning => (AppColors.warn, 'Scanning…', true),
      LmConnectionState.connecting => (AppColors.warn, 'Connecting…', true),
      LmConnectionState.connected => (AppColors.good, 'Connected', false),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _StatusDot(color: dotColor, pulsing: pulsing),
                const SizedBox(width: 10),
                Text(label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    )),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: state.isLiveHardware
                        ? AppColors.accentDim
                        : AppColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.stroke),
                  ),
                  child: Text(
                    state.isLiveHardware ? 'LIVE' : 'MOCK',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              state.source.name,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor:
                      connected ? AppColors.surfaceHigh : AppColors.accent,
                  foregroundColor:
                      connected ? AppColors.textPrimary : Colors.black,
                ),
                onPressed: () =>
                    connected ? state.disconnect() : state.connect(),
                icon: Icon(connected
                    ? LucideIcons.unlink
                    : LucideIcons.link),
                label: Text(connected ? 'Disconnect' : 'Connect'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Status dot; gently pulses (scale/opacity) while scanning or connecting.
class _StatusDot extends StatefulWidget {
  const _StatusDot({required this.color, required this.pulsing});

  final Color color;
  final bool pulsing;

  @override
  State<_StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<_StatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _opacity = Tween(begin: 1.0, end: 0.25).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(_StatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Repeat forever while pulsing, stop with full opacity otherwise.
    if (widget.pulsing && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.pulsing && _controller.isAnimating) {
      _controller.stop();
      unawaited(_controller.animateTo(0,
          duration: const Duration(milliseconds: 200)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: widget.color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: widget.color.withValues(alpha: 0.35), blurRadius: 8),
        ],
      ),
      child: widget.pulsing
          ? FadeTransition(opacity: _opacity, child: const SizedBox.expand())
          : null,
    );
  }
}
