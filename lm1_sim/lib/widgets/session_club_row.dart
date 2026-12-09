// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/shot.dart';
import '../state/sim_state.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';

/// One club row: label, shot count, avg carry, best carry, avg smash.
/// Tap expands to that club's per-shot mini list.
class SessionClubRow extends StatefulWidget {
  const SessionClubRow({
    super.key,
    required this.clubId,
    required this.shots,
  });

  /// Club id these shots were hit with; resolved to a display label via
  /// [SimStateScope] (falling back to the shots' label snapshot).
  final String clubId;

  /// All shots of this club (newest first).
  final List<Shot> shots;

  @override
  State<SessionClubRow> createState() => _SessionClubRowState();
}

class _SessionClubRowState extends State<SessionClubRow> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = SimStateScope.of(context);
    final useMeters = state.useMeters;
    final stats = ShotStats.compute(widget.shots);
    final title = state.clubById(widget.clubId)?.label ??
        widget.shots.first.clubLabel;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.stroke),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(
                      title,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  _cell(colors, stats.count.toString(), 'shots'),
                  _cell(
                    colors,
                      Units.dist(stats.avgCarryYards, useMeters,
                          suffixYd: '', suffixM: ''),
                      'avg ${useMeters ? 'm' : 'yd'}'),
                  _cell(
                    colors,
                      Units.dist(stats.bestCarryYards, useMeters,
                          suffixYd: '', suffixM: ''),
                      'best ${useMeters ? 'm' : 'yd'}'),
                  _cell(colors, stats.avgSmash.toStringAsFixed(2), 'smash'),
                  Icon(
                    _expanded
                        ? LucideIcons.chevronUp
                        : LucideIcons.chevronDown,
                    color: colors.textSecondary,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.stroke)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                children: [
                  for (var i = 0; i < widget.shots.length; i++)
                    _shotRow(colors, 
                        widget.shots[i], widget.shots.length - i, useMeters),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(AppPalette colors, String value, String label) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 10,
              ),
            ),
          ],
        ),
      );

  Widget _shotRow(AppPalette colors, Shot shot, int number, bool meters) {
    final avg = ShotStats.compute(widget.shots).avgCarryYards;
    final dev = (shot.carryYards - avg).abs();
    final dotColor = dev <= 5
        ? colors.good
        : dev <= 12
            ? colors.warn
            : colors.bad;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 44,
            child: Text(
              '#$number',
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              'Carry ${Units.dist(shot.carryYards, meters, suffixYd: ' yd', suffixM: ' m')}',
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            'Ball ${shot.ballSpeedMph.round()} mph · Smash ${shot.smashFactor.toStringAsFixed(2)}',
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
