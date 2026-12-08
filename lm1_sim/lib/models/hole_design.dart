/// User-tweakable geometry for the FIELD tab's practice hole: where the
/// green sits, how wide the fairway is, whether it bends, and where the
/// bunkers are. Pure background geometry — shots always plot at their real
/// (offline, carry) spots regardless of the design.
enum FairwayWidth { narrow, standard, wide }

enum Dogleg { none, left, right }

enum Bunkers { none, left, right, both }

class HoleDesign {
  const HoleDesign({
    this.greenDistanceYards = 145,
    this.fairwayWidth = FairwayWidth.standard,
    this.dogleg = Dogleg.none,
    this.bunkers = Bunkers.none,
  });

  /// The stock hole: 145 yd straightaway, standard fairway, no bunkers.
  static const HoleDesign defaults = HoleDesign();

  /// Distance from the tee to the center of the green, in yards.
  final double greenDistanceYards;

  final FairwayWidth fairwayWidth;
  final Dogleg dogleg;
  final Bunkers bunkers;

  /// Total fairway width in yards: ~12 / ~18 / ~26 for the three sizes.
  double get fairwayWidthYards => switch (fairwayWidth) {
        FairwayWidth.narrow => 12,
        FairwayWidth.standard => 18,
        FairwayWidth.wide => 26,
      };

  HoleDesign copyWith({
    double? greenDistanceYards,
    FairwayWidth? fairwayWidth,
    Dogleg? dogleg,
    Bunkers? bunkers,
  }) {
    return HoleDesign(
      greenDistanceYards: greenDistanceYards ?? this.greenDistanceYards,
      fairwayWidth: fairwayWidth ?? this.fairwayWidth,
      dogleg: dogleg ?? this.dogleg,
      bunkers: bunkers ?? this.bunkers,
    );
  }

  Map<String, dynamic> toJson() => {
        'greenDistanceYards': greenDistanceYards,
        'fairwayWidth': fairwayWidth.name,
        'dogleg': dogleg.name,
        'bunkers': bunkers.name,
      };

  /// Tolerant decode: unknown/missing fields fall back to defaults so an
  /// old or corrupt payload never breaks the map.
  static HoleDesign fromJson(Map<String, dynamic> json) {
    T? find<T extends Enum>(String key, List<T> values) {
      final name = json[key];
      if (name is String) {
        for (final v in values) {
          if (v.name == name) return v;
        }
      }
      return null;
    }

    final d = json['greenDistanceYards'];
    final distance = d is num ? d.toDouble() : null;

    return HoleDesign(
      greenDistanceYards:
          distance == null || distance < 20 || distance > 400
              ? defaults.greenDistanceYards
              : distance,
      fairwayWidth:
          find('fairwayWidth', FairwayWidth.values) ?? defaults.fairwayWidth,
      dogleg: find('dogleg', Dogleg.values) ?? defaults.dogleg,
      bunkers: find('bunkers', Bunkers.values) ?? defaults.bunkers,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HoleDesign &&
      other.greenDistanceYards == greenDistanceYards &&
      other.fairwayWidth == fairwayWidth &&
      other.dogleg == dogleg &&
      other.bunkers == bunkers;

  @override
  int get hashCode =>
      Object.hash(greenDistanceYards, fairwayWidth, dogleg, bunkers);
}
