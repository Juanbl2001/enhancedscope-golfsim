// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../state/sim_state.dart';
import '../theme/app_theme.dart';
import '../widgets/session_club_row.dart';
import '../widgets/session_csv_sheet.dart';
import '../widgets/stats_carry_trend_chart.dart';
import '../widgets/stats_summary_header.dart';

/// Trackman-style session review: summary metrics, carry-trend chart for the
/// selected club, per-club breakdown, CSV export.
class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = SimStateScope.of(context);
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final allShots = state.shots;
        if (allShots.isEmpty) return const _EmptySession();

        // Chronological order = reverse of stored (newest-first) list.
        final clubShots = state.selectedClubShots.reversed.toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Row(
              children: [
                Text(
                  'Sessions',
                  style: AppType.pageTitle(colors),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => showSessionCsvSheet(context, allShots),
                  icon: Icon(LucideIcons.share,
                      size: 16, color: colors.accent),
                  label: Text(
                    'Export CSV',
                    style: TextStyle(
                      color: colors.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            StatsSummaryHeader(stats: state.allStats),
            const SizedBox(height: 14),
            CarryTrendChart(shots: clubShots),
            const SizedBox(height: 14),
            Text(
              'CLUB BREAKDOWN',
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            ..._clubGroups(state),
            const SizedBox(height: 16),
            const _UploadNote(),
          ],
        );
      },
    );
  }

  /// One row per club present in the session, in bag order first, then any
  /// clubs that were removed from the bag (shots keep their label snapshot).
  static List<Widget> _clubGroups(SimState state) {
    final groups = state.shotsByClub;
    // Bag order first, then leftover ids (removed clubs) in first-seen order.
    final orderedIds = <String>[
      ...state.clubs.map((c) => c.id).where(groups.containsKey),
      ...groups.keys.where((id) => state.clubById(id) == null),
    ];
    return [
      for (final id in orderedIds)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SessionClubRow(
            clubId: id,
            shots: groups[id]!,
          ),
        ),
    ];
  }
}

/// Says what is still waiting on the phone, so uploaded and pending
/// sessions are never a guess.
class _UploadNote extends StatelessWidget {
  const _UploadNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = SimStateScope.of(context);
    final sessions = state.pendingSessionCount;
    final text = sessions == 0
        ? 'No earlier sessions are waiting on this phone.'
        : '$sessions earlier session${sessions == 1 ? '' : 's'} '
            '(${state.pendingShotCount} shots) are saved on this phone and '
            'will be removed once they are uploaded to your PC.';
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: colors.textSecondary,
        fontSize: 12,
        height: 1.5,
      ),
    );
  }
}

class _EmptySession extends StatelessWidget {
  const _EmptySession();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return  Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.circleDot,
              size: 56, color: colors.accentDim),
          const SizedBox(height: 14),
          Text(
            'No shots yet',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Hit shots on Range. Your session review shows up here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
