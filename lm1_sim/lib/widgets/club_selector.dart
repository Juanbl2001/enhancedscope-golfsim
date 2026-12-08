// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../state/sim_state.dart';
import '../theme/app_theme.dart';
import 'club_manager_sheet.dart';

/// Horizontally scrollable club chips built from the editable bag of
/// [ClubProfile]s in `SimState.clubs`. Selected chip is highlighted with
/// [AppColors.accent]; tapping calls `SimStateScope.of(context).selectClub`.
/// A trailing "+" chip opens the club manager sheet.
class ClubSelector extends StatelessWidget {
  const ClubSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SimStateScope.of(context);
    final selectedId = state.selectedClubId;

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        // One extra item for the "+" (manage) chip.
        itemCount: state.clubs.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        itemBuilder: (context, i) {
          if (i == state.clubs.length) {
            return const _AddClubChip();
          }
          final club = state.clubs[i];
          return _ClubChip(
            label: club.label,
            selected: club.id == selectedId,
            onTap: () => state.selectClub(club.id),
          );
        },
      ),
    );
  }
}

class _ClubChip extends StatelessWidget {
  const _ClubChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accent : AppColors.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.accent : AppColors.stroke,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected
                    ? const Color(0xFF0D1117) // dark text on lime
                    : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Trailing chip that opens the club manager bottom sheet.
class _AddClubChip extends StatelessWidget {
  const _AddClubChip();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: const StadiumBorder(side: BorderSide(color: AppColors.stroke)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => showClubManager(context),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Center(
            child: Icon(
              LucideIcons.plus,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
