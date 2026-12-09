// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/shot.dart';
import '../theme/app_theme.dart';

/// Club filter chips for the field screen: an "ALL" chip plus one chip per
/// club in the bag. Selecting ALL switches the map to per-club coloring.
class FieldClubFilter extends StatelessWidget {
  const FieldClubFilter({
    super.key,
    required this.clubs,
    required this.selectedClubId,
    required this.allMode,
    required this.onSelectClub,
    required this.onSelectAll,
  });

  final List<ClubProfile> clubs;
  final String selectedClubId;
  final bool allMode;
  final ValueChanged<String> onSelectClub;
  final VoidCallback onSelectAll;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: clubs.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          if (i == 0) {
            return _Chip(
              label: 'ALL',
              selected: allMode,
              color: colors.textSecondary,
              onTap: onSelectAll,
            );
          }
          final club = clubs[i - 1];
          return _Chip(
            label: club.label,
            selected: !allMode && club.id == selectedClubId,
            color: colors.accent,
            onTap: () => onSelectClub(club.id),
          );
        },
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: selected ? colors.accentDim : colors.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? colors.accent : colors.stroke,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? colors.accent : colors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
