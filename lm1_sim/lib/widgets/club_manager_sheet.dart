// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/shot.dart';
import '../state/sim_state.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';

/// Modal bottom sheet for managing the bag of clubs: rename, delete, select,
/// and add custom clubs. Tapping a club name starts an inline rename; a small
/// "SELECT" action picks it (chip-style selection stays in the main screen).
Future<void> showClubManager(BuildContext context) {
  final colors = context.colors;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.surfaceHigh,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _ClubManagerSheet(),
  );
}

class _ClubManagerSheet extends StatelessWidget {
  const _ClubManagerSheet();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = SimStateScope.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'MY CLUBS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final club in state.clubs)
              _ClubRow(
                key: ValueKey(club.id),
                club: club,
              ),
            const SizedBox(height: 12),
            const _AddClubSection(),
          ],
        ),
      ),
    );
  }
}

/// One club row: tap the name area to rename inline, small SELECT action,
/// delete icon with confirmation.
class _ClubRow extends StatelessWidget {
  const _ClubRow({super.key, required this.club});

  final ClubProfile club;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = SimStateScope.of(context);
    final meters = state.useMeters;
    final shotCount = state.shotsByClub[club.id]?.length ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.stroke),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ClubNameField(club: club),
                const SizedBox(height: 2),
                Text(
                  'Tap name to rename · ~${Units.dist(club.carryYards, meters, suffixYd: ' yd', suffixM: ' m')}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (club.isCustom) ...[
            const SizedBox(width: 6),
            const _CustomBadge(),
          ],
          TextButton(
            onPressed: () {
              state.selectClub(club.id);
              Navigator.of(context).pop();
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 36),
            ),
            child: Text(
              'SELECT',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: colors.accent,
              ),
            ),
          ),
          IconButton(
            icon: Icon(LucideIcons.trash2,
                size: 20, color: colors.textSecondary),
            tooltip: 'Delete club',
            onPressed: () =>
                _confirmDelete(context, shotCount: shotCount),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, {required int shotCount}) {
    final colors = context.colors;
    final state = SimStateScope.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.surfaceHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.stroke),
        ),
        title: const Text(
          'Remove club?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Text(
          shotCount > 0
              ? 'Remove "${club.label}" from your bag? '
                  '$shotCount shots recorded keep their name.'
              : 'Remove "${club.label}" from your bag? This cannot be undone.',
          style: TextStyle(
              fontSize: 13, color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: colors.bad),
            onPressed: () {
              state.removeClub(club.id);
              Navigator.of(dialogContext).pop();
            },
            child: Text(
              'Remove',
              style: TextStyle(color: colors.onAccent),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small "CUSTOM" pill shown for user-added clubs.
class _CustomBadge extends StatelessWidget {
  const _CustomBadge();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'CUSTOM',
        style: TextStyle(
          fontSize: 8,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: colors.accent,
        ),
      ),
    );
  }
}

/// Inline rename field: shows the club label; commits on save (keyboard
/// done action) or tapping outside via [SimState.renameClub].
class _ClubNameField extends StatefulWidget {
  const _ClubNameField({required this.club});

  final ClubProfile club;

  @override
  State<_ClubNameField> createState() => _ClubNameFieldState();
}

class _ClubNameFieldState extends State<_ClubNameField> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.club.label);
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _commit() {
    SimStateScope.of(context).renameClub(widget.club.id, _controller.text);
    _focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      onSubmitted: (_) => _commit(),
      onTapOutside: (_) => _commit(),
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
      decoration: const InputDecoration(
        isDense: true,
        border: InputBorder.none,
        contentPadding: EdgeInsets.symmetric(vertical: 8),
      ),
    );
  }
}

/// "ADD CLUB" section: name + optional carry estimate + Add button.
class _AddClubSection extends StatefulWidget {
  const _AddClubSection();

  @override
  State<_AddClubSection> createState() => _AddClubSectionState();
}

class _AddClubSectionState extends State<_AddClubSection> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _carryController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _carryController.dispose();
    super.dispose();
  }

  void _add() {
    final label = _nameController.text.trim();
    if (label.isEmpty) return;
    final meters = SimStateScope.of(context).useMeters;
    final carry = double.tryParse(_carryController.text.trim());
    // Input is in the current display unit; the model stores yards.
    final carryYards =
        carry == null ? null : (meters ? Units.mToYards(carry) : carry);
    SimStateScope.of(context).addClub(label, carryYards: carryYards);
    _nameController.clear();
    _carryController.clear();
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final meters = SimStateScope.of(context).useMeters;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'ADD CLUB',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          _AddTextField(
            controller: _nameController,
            hint: 'Club name (e.g. Hybrid 4)',
          ),
          const SizedBox(height: 8),
          _AddTextField(
            controller: _carryController,
            hint: meters
                ? 'Carry estimate in meters (optional)'
                : 'Carry estimate in yards (optional)',
            number: true,
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: _add,
            style: FilledButton.styleFrom(
              backgroundColor: colors.accentFill,
              foregroundColor: colors.onAccent,
              minimumSize: const Size.fromHeight(44),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}

class _AddTextField extends StatelessWidget {
  const _AddTextField({
    required this.controller,
    required this.hint,
    this.number = false,
  });

  final TextEditingController controller;
  final String hint;
  final bool number;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return TextField(
      controller: controller,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: colors.textPrimary,
      ),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: colors.textSecondary,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        filled: true,
        fillColor: colors.surfaceHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colors.stroke),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colors.stroke),
        ),
      ),
    );
  }
}
