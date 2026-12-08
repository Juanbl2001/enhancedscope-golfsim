/// User-tweakable geometry for the FIELD tab's practice hole: where the
/// green sits, how wide the fairway is, and where the bunkers are. Pure
/// background geometry, so shots always plot at their real (offline,
/// carry) spots regardless of the design.
enum Bunkers { none, left, right, both }

class HoleDesign {
  const HoleDesign({
    this.greenDistanceYards = 145,
    this.fairwayWidthYards = 45,
    this.bunkers = Bunkers.none,
  });

  /// The stock hole: 145 yd straightaway, 45 yd fairway, no bunkers.
  static const HoleDesign defaults = HoleDesign();

  /// Fairway width range the slider offers, in yards.
  static const minFairwayWidthYards = 20.0;
  static const maxFairwayWidthYards = 80.0;

  /// Distance from the tee to the center of the green, in yards.
  final double greenDistanceYards;

  /// Total fairway width in yards. Drawn to scale with the shot dots.
  final double fairwayWidthYards;

  final Bunkers bunkers;

  HoleDesign copyWith({
    double? greenDistanceYards,
    double? fairwayWidthYards,
    Bunkers? bunkers,
  }) {
    return HoleDesign(
      greenDistanceYards: greenDistanceYards ?? this.greenDistanceYards,
      fairwayWidthYards: fairwayWidthYards ?? this.fairwayWidthYards,
      bunkers: bunkers ?? this.bunkers,
    );
  }

  Map<String, dynamic> toJson() => {
        'greenDistanceYards': greenDistanceYards,
        'fairwayWidthYards': fairwayWidthYards,
        'bunkers': bunkers.name,
      };

  /// Tolerant decode: unknown, missing or old-format fields fall back to
  /// defaults so an old or corrupt payload never breaks the map. The
  /// fairway width used to be stored as a preset name ("standard"), which
  /// is no longer understood.
  static HoleDesign fromJson(Map<String, dynamic> json) {
    final d = json['greenDistanceYards'];
    final distance = d is num ? d.toDouble() : null;
    final w = json['fairwayWidthYards'];
    final width = w is num ? w.toDouble() : null;
    final bunkerName = json['bunkers'];
    Bunkers? bunkers;
    if (bunkerName is String) {
      for (final v in Bunkers.values) {
        if (v.name == bunkerName) bunkers = v;
      }
    }

    return HoleDesign(
      greenDistanceYards:
          distance == null || distance < 20 || distance > 400
              ? defaults.greenDistanceYards
              : distance,
      fairwayWidthYards: width == null ||
              width < minFairwayWidthYards ||
              width > maxFairwayWidthYards
          ? defaults.fairwayWidthYards
          : width,
      bunkers: bunkers ?? defaults.bunkers,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HoleDesign &&
      other.greenDistanceYards == greenDistanceYards &&
      other.fairwayWidthYards == fairwayWidthYards &&
      other.bunkers == bunkers;

  @override
  int get hashCode =>
      Object.hash(greenDistanceYards, fairwayWidthYards, bunkers);
}
