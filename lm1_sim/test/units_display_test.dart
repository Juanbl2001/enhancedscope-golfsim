// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lm1_sim/models/shot.dart';
import 'package:lm1_sim/state/units.dart';
import 'package:lm1_sim/theme/app_theme.dart';
import 'package:lm1_sim/widgets/field_stats_strip.dart';

Shot _shot(int id, double carry, double offline) => Shot(
      id: 's$id',
      timestamp: DateTime(2026, 12, 9, 10, id),
      clubId: 'driver',
      clubLabel: 'Driver',
      ballSpeedMph: 140,
      clubSpeedMph: 98,
      carryYards: carry,
      totalYards: carry + 22,
      modeledOfflineYards: offline,
    );

/// Wraps a widget in one of the app's real themes, so `context.colors`
/// resolves the way it does in the running app.
Widget _host(Widget child, {bool dark = true}) => MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: Scaffold(body: Center(child: child)),
    );

/// "<number> yd", optionally followed by " R" or " L".
final _yardsDistance = RegExp(r'^\S*\d+(\.\d)? yd( [RL])?$');

void main() {
  group('Units', () {
    test('value() prints the number only, in the active unit', () {
      expect(Units.value(187.3, false), '187');
      expect(Units.value(187.3, true), '171');
      expect(Units.value(4.47, false, digits: 1), '4.5');
      expect(Units.value(4.47, true, digits: 1), '4.1');
    });

    test('dist() is value() plus exactly one unit', () {
      for (final meters in [false, true]) {
        expect(Units.dist(187.3, meters),
            '${Units.value(187.3, meters)} ${Units.unitLabel(meters)}');
      }
    });
  });

  group('FieldStatsStrip', () {
    final stats = ShotStats.compute([
      _shot(1, 214, 2.5),
      _shot(2, 198, -1.5),
    ]);

    /// Every text on the strip, in a widget tree using [theme].
    Future<List<String>> texts(WidgetTester tester, Widget widget,
        {bool dark = true}) async {
      await tester.pumpWidget(_host(widget, dark: dark));
      return tester.widgetList<Text>(find.byType(Text)).map((t) => t.data!).toList();
    }

    testWidgets('shows each distance once, with one unit (yards)',
        (tester) async {
      final found = await texts(tester, FieldStatsStrip(stats: stats));
      expect(found, contains('0.5 yd R'));
      for (final t in found.where((t) => t.contains('yd'))) {
        expect(t.indexOf('yd'), t.lastIndexOf('yd'), reason: t);
        expect(t, matches(_yardsDistance), reason: t);
      }
    });

    testWidgets('shows each distance once, with one unit (meters)',
        (tester) async {
      final found =
          await texts(tester, FieldStatsStrip(stats: stats, useMeters: true));
      expect(found, contains('0.5 m R'));
      expect(found.any((t) => t.contains('m m') || t.contains('yd')), isFalse);
    });

    testWidgets('renders in the light theme', (tester) async {
      final found =
          await texts(tester, FieldStatsStrip(stats: stats), dark: false);
      expect(found, contains('AVG CARRY'));
      expect(tester.takeException(), isNull);
    });
  });
}
