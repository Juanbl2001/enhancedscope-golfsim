// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/shot.dart';
import '../state/sim_state.dart';
import '../state/units.dart';
import '../theme/app_theme.dart';

/// Session shot table for one club, newest first. Highlights the best-carry
/// row's carry cell with a subtle good-color tint.
class ShotTable extends StatelessWidget {
  const ShotTable({super.key, required this.shots});

  final List<Shot> shots;

  static const _columns = ['#', 'Time', 'Ball', 'Carry', 'Total', 'Smash'];
  static const _colWidths = <double>[0.08, 0.17, 0.17, 0.20, 0.20, 0.18];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final useMeters = SimStateScope.of(context).useMeters;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.stroke),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          const _HeaderRow(),
          ...shots.asMap().entries.map((e) => _rowFor(e, useMeters)),
        ],
      ),
    );
  }

  Widget _rowFor(MapEntry<int, Shot> entry, bool useMeters) {
    final index = entry.key;
    final shot = entry.value;
    final isBest = shot.carryYards >= _bestCarry;
    return _DataRow(
      shot: shot,
      rowNumber: shots.length - index, // newest-first numbering: 1..n
      isBestCarry: isBest,
      useMeters: useMeters,
    );
  }

  double get _bestCarry {
    if (shots.isEmpty) return 0;
    return shots.map((s) => s.carryYards).reduce((a, b) => a > b ? a : b);
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      color: colors.surfaceHigh,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          for (var i = 0; i < ShotTable._columns.length; i++)
            Expanded(
              flex: (ShotTable._colWidths[i] * 100).round(),
              child: Text(
                ShotTable._columns[i],
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: colors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  const _DataRow({
    required this.shot,
    required this.rowNumber,
    required this.isBestCarry,
    required this.useMeters,
  });

  final Shot shot;
  final int rowNumber;
  final bool isBestCarry;

  /// Distances display in meters when on; models stay in yards.
  final bool useMeters;

  static String _formatTime(DateTime t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    String f(double v) => v.toStringAsFixed(1);
    final cells = <String>[
      '$rowNumber',
      _formatTime(shot.timestamp),
      f(shot.ballSpeedMph),
      Units.dist(shot.carryYards, useMeters, digits: 1),
      Units.dist(shot.totalYards, useMeters, digits: 1),
      shot.smashFactor.toStringAsFixed(2),
    ];

    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.stroke, width: 0.5)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: (ShotTable._colWidths[i] * 100).round(),
              child: _cell(colors, i, cells[i]),
            ),
        ],
      ),
    );
  }

  Widget _cell(AppPalette colors, int column, String text) {
    final isCarry = column == 3;
    final style = TextStyle(
      fontSize: 12,
      fontWeight: column == 0 || isCarry ? FontWeight.w700 : FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: isCarry && isBestCarry ? colors.good : colors.textPrimary,
    );

    Widget cell = Text(
      text,
      style: style,
      overflow: TextOverflow.ellipsis,
    );
    if (isCarry && isBestCarry) {
      cell = Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: colors.good.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: cell,
      );
      // Give the tinted pill a little breathing room inside its flex cell.
      cell = Padding(padding: const EdgeInsets.only(right: 6), child: cell);
    }
    return cell;
  }
}
