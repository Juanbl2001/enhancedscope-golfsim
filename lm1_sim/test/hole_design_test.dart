import 'package:flutter_test/flutter_test.dart';
import 'package:lm1_sim/models/hole_design.dart';

void main() {
  test('defaults are sensible', () {
    const d = HoleDesign.defaults;
    expect(d.greenDistanceYards, 145);
    expect(d.fairwayWidth, FairwayWidth.standard);
    expect(d.dogleg, Dogleg.none);
    expect(d.bunkers, Bunkers.none);
    expect(d.fairwayWidthFraction, 0.65);
  });

  test('JSON round trip preserves every field', () {
    const design = HoleDesign(
      greenDistanceYards: 210.5,
      fairwayWidth: FairwayWidth.wide,
      dogleg: Dogleg.left,
      bunkers: Bunkers.both,
    );
    final restored = HoleDesign.fromJson(design.toJson());
    expect(restored, design);
  });

  test('unknown or missing fields fall back to defaults', () {
    final restored = HoleDesign.fromJson({
      'greenDistanceYards': 999, // out of range
      'fairwayWidth': 'huge', // unknown
      // dogleg + bunkers missing
    });
    expect(restored, HoleDesign.defaults);
  });

  test('fromJson accepts an empty map', () {
    expect(HoleDesign.fromJson(const {}), HoleDesign.defaults);
  });

  test('copyWith overrides only given fields', () {
    const base = HoleDesign.defaults;
    final tweaked =
        base.copyWith(greenDistanceYards: 88, dogleg: Dogleg.right);
    expect(tweaked.greenDistanceYards, 88);
    expect(tweaked.dogleg, Dogleg.right);
    expect(tweaked.fairwayWidth, base.fairwayWidth);
    expect(tweaked.bunkers, base.bunkers);
  });
}
