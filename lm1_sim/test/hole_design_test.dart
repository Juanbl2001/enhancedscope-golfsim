import 'package:flutter_test/flutter_test.dart';
import 'package:lm1_sim/models/hole_design.dart';

void main() {
  test('defaults are sensible', () {
    const d = HoleDesign.defaults;
    expect(d.greenDistanceYards, 145);
    expect(d.fairwayWidthYards, 45);
    expect(d.bunkers, Bunkers.none);
  });

  test('JSON round trip preserves every field', () {
    const design = HoleDesign(
      greenDistanceYards: 210.5,
      fairwayWidthYards: 62.5,
      bunkers: Bunkers.both,
    );
    final restored = HoleDesign.fromJson(design.toJson());
    expect(restored, design);
  });

  test('unknown or missing fields fall back to defaults', () {
    final restored = HoleDesign.fromJson({
      'greenDistanceYards': 999, // out of range
      'fairwayWidthYards': 500, // out of range
      'bunkers': 'everywhere', // unknown
    });
    expect(restored, HoleDesign.defaults);
  });

  test('an old preset name for the fairway width falls back to default',
      () {
    final restored = HoleDesign.fromJson({'fairwayWidth': 'wide'});
    expect(restored.fairwayWidthYards, HoleDesign.defaults.fairwayWidthYards);
  });

  test('fromJson accepts an empty map', () {
    expect(HoleDesign.fromJson(const {}), HoleDesign.defaults);
  });

  test('copyWith overrides only given fields', () {
    const base = HoleDesign.defaults;
    final tweaked =
        base.copyWith(greenDistanceYards: 88, bunkers: Bunkers.right);
    expect(tweaked.greenDistanceYards, 88);
    expect(tweaked.bunkers, Bunkers.right);
    expect(tweaked.fairwayWidthYards, base.fairwayWidthYards);
  });
}
