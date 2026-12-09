/// Unit conversion + display formatting helpers.
///
/// Geometry and the data models stay in yards internally; only displayed
/// numbers/labels go through [Units].
class Units {
  Units._();

  static const metersPerYard = 0.9144;

  static double yardsToM(double y) => y * metersPerYard;

  static double mToYards(double m) => m / metersPerYard;

  /// Internal yards -> display value in the active unit.
  static double toDisplay(double yards, bool meters) =>
      meters ? yardsToM(yards) : yards;

  /// Short unit label for the active unit.
  static String unitLabel(bool meters) => meters ? 'm' : 'yd';

  /// Formats an internal-yards value as a bare number in the current unit,
  /// for layouts that print the unit separately. Same rounding as [dist].
  static String value(double yards, bool meters, {int digits = 0}) =>
      dist(yards, meters, digits: digits, suffixYd: '', suffixM: '');

  /// Formats an internal-yards value in the current unit, e.g.
  /// `dist(142, false)` → "142 yd", `dist(142, true)` → "130 m".
  ///
  /// [digits] forces decimals; with `digits: 0` values below 10 that are not
  /// whole still keep 1 decimal (offline/dispersion style).
  static String dist(
    double yards,
    bool meters, {
    int digits = 0,
    String? suffixYd,
    String? suffixM,
  }) {
    final v = toDisplay(yards, meters);
    final suffix = meters ? (suffixM ?? ' m') : (suffixYd ?? ' yd');
    String text;
    if (digits > 0) {
      text = v.toStringAsFixed(digits);
    } else if (v.abs() < 10 && (v - v.roundToDouble()).abs() > 1e-9) {
      text = v.toStringAsFixed(1);
    } else {
      text = v.round().toString();
    }
    return suffix.isEmpty ? text : '$text$suffix';
  }
}
