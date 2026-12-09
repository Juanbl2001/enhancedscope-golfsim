// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// How to use the practice app. Plain steps, no decorative punctuation.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children:  [
        Text('User guide', style: AppType.pageTitle(colors)),
        const SizedBox(height: 6),
        Text(
          'A practice board for the Shot Scope LM1. Distances are in yards by default; switch to meters in the menu under Appearance.',
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 16),
        const _Step(
          n: '1',
          title: 'Connect first',
          body:
              'Open Connect and tap Connect. The status turns green when the monitor is ready. Until a real LM1 is paired, this links a practice device so you can use every screen.',
        ),
        const _Step(
          n: '2',
          title: 'Choose a club',
          body:
              'On Range, tap a club chip. Tap + to add a club, rename one, or remove one. For a new club, enter a name and a typical carry. That carry only shapes practice shots.',
        ),
        const _Step(
          n: '3',
          title: 'Hit a shot',
          body:
              'Tap Hit shot. Club speed, ball speed, smash, carry, and total update for the selected club. Hit shot stays off until you are connected. The row under the button opens Connect.',
        ),
        const _Step(
          n: '4',
          title: 'Read the field',
          body:
              'Field is a top-down view of where balls landed. Each dot is a shot. The oval is the usual spread for that club. Pinch to zoom. Tap All to compare clubs by color.',
        ),
        const _Step(
          n: '5',
          title: 'Watch the tracer',
          body:
              'Tracer draws the ball flight from the side and from above. Use the arrows to move through shots for the selected club.',
        ),
        const _Step(
          n: '6',
          title: 'Review the session',
          body:
              'Sessions shows averages, a carry chart, and a breakdown by club. Export CSV copies the session so you can paste it into a spreadsheet. Every shot is saved on this phone as you hit it. Tap End session on Range when you are done practicing; the shots then wait until you upload them to your PC.',
        ),
        const SizedBox(height: 8),
        const _Note(
          title: 'What is measured',
          body:
              'The LM1 measures club speed, ball speed, smash, carry, and total. Launch, apex, spin, and offline are estimates drawn in the app so the tracer and field have a shape. Treat those as a guide, not as a tour number.',
        ),
        const SizedBox(height: 8),
        const _Note(
          title: 'Not ready yet',
          body:
              'Real bluetooth from the LM1 is not connected yet. When that pairing is added, Connect is the only screen that changes. Range, Field, Tracer, and Sessions stay the same.',
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.title, required this.body});

  final String n;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.stroke),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.surfaceHigh,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.accentDim),
              ),
              child: Text(
                n,
                style: TextStyle(
                  color: colors.accent,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppType.section(colors)),
          const SizedBox(height: 6),
          Text(
            body,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
