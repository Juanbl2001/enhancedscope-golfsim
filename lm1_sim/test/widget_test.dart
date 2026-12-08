import 'package:flutter_test/flutter_test.dart';
import 'package:lm1_sim/main.dart';

void main() {
  testWidgets('app builds with bottom navigation', (tester) async {
    await tester.pumpWidget(const Lm1SimApp());
    expect(find.text('Range'), findsOneWidget);
    expect(find.text('Tracer'), findsOneWidget);
  });
}
