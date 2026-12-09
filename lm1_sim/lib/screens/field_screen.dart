// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/shot.dart';
import '../state/sim_state.dart';
import '../theme/app_theme.dart';
import '../widgets/field_club_filter.dart';
import '../widgets/field_map.dart';
import '../widgets/field_stats_strip.dart';
import '../widgets/hole_design_sheet.dart';

/// FIELD tab — a Trackman-style top-down landing-area map ("where are the
/// balls going"): shot dots, a ±1σ dispersion ellipse for the selected club,
/// and per-club coloring when the ALL chip is active.
class FieldScreen extends StatefulWidget {
  const FieldScreen({super.key});

  @override
  State<FieldScreen> createState() => _FieldScreenState();
}

class _FieldScreenState extends State<FieldScreen> {
  /// True while the ALL chip is selected (dots colored per club, no ellipse).
  bool _allMode = false;

  /// Distinguishable dot colors cycled across clubs in ALL mode.
  static const _palette = [
    Color(0xFFB4FF39), // lime
    Color(0xFF4DA3FF), // blue
    Color(0xFFFF8A3D), // orange
    Color(0xFFE86CFF), // magenta
    Color(0xFFFFE066), // yellow
    Color(0xFF54E6C1), // teal
  ];

  Map<String, Color> _clubColors(List<ClubProfile> clubs) {
    final map = <String, Color>{};
    for (var i = 0; i < clubs.length; i++) {
      map[clubs[i].id] = _palette[i % _palette.length];
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = SimStateScope.of(context);
    final clubs = state.clubs;

    // In ALL mode plot every shot; otherwise just the selected club's.
    final shots = _allMode ? state.shots : state.selectedClubShots;
    final stats = _allMode ? state.allStats : state.stats;
    final clubColors = _clubColors(clubs);

    // Legend only lists clubs that actually have shots on the map.
    final legendClubs = _allMode
        ? clubs
            .where((c) => (state.shotsByClub[c.id] ?? const []).isNotEmpty)
            .toList()
        : const <ClubProfile>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        FieldClubFilter(
          clubs: clubs,
          selectedClubId: state.selectedClubId,
          allMode: _allMode,
          onSelectClub: (id) {
            setState(() {
              _allMode = false;
              state.selectClub(id);
            });
          },
          onSelectAll: () => setState(() => _allMode = true),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _allMode ? 'ALL CLUBS' : state.selectedClub.label.toUpperCase(),
                    style: AppType.section(colors),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Customize hole',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  LucideIcons.settings2,
                  size: 18,
                  color: colors.textSecondary,
                ),
                onPressed: () => showHoleDesignSheet(context),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Stack(
              children: [
                FieldMap(
                  shots: shots,
                  stats: stats,
                  allMode: _allMode,
                  clubColors: clubColors,
                ),
                if (shots.isEmpty)
                  const Center(child: _EmptyState()),
              ],
            ),
          ),
        ),
        if (legendClubs.isNotEmpty)
          _Legend(clubs: legendClubs, clubColors: clubColors),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: FieldStatsStrip(stats: stats, useMeters: state.useMeters),
        ),
      ],
    );
  }
}

/// Below-map legend shown in ALL mode: club name + its dot color.
class _Legend extends StatelessWidget {
  const _Legend({required this.clubs, required this.clubColors});

  final List<ClubProfile> clubs;
  final Map<String, Color> clubColors;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: SizedBox(
        height: 26,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: clubs.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, i) {
            final club = clubs[i];
            final color = clubColors[club.id] ?? colors.accent;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  club.label,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.stroke),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.circleDot,
            color: colors.accent,
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            'Hit some shots to map your landing area',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Landings appear on the range as you hit',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textSecondary.withValues(alpha: 0.9),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
