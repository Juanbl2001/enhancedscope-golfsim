import 'dart:math' as math;
import 'dart:ui' show Offset;

/// Pure geometry helpers for the Tracer screen.
///
/// Everything here works in "flight space" — plain doubles, no Flutter
/// widgets or painters — so the same math can later be swapped for a real
/// aerodynamic integrator (drag + spin decay) without touching the UI.
///
/// Coordinate conventions:
///  * SIDE view: x = downrange distance (yards), y = shot height (yards).
///    Origin (0, 0) is the ball's launch position at ground level.
///  * TOP view:  x = downrange distance (yards), y = lateral offset (yards),
///    positive = right of the target line (as seen from the tee).
///
/// The side path is built from two cubic Bézier segments plus a short
/// ground run-out:
///
///   segment A: launch  -> apex   (tangent at launch = launch angle,
///                                 tangent at apex = flat)
///   segment B: apex    -> carry  (steep-ish descending tangent, ~-55°)
///   segment C: carry   -> total  (straight roll along the ground)
///
/// This is an approximation, not physics — the segment shapes are chosen so
/// the curve visually matches a doppler-style tracer: fast flat-ish rise,
/// long float near apex, steeper descent than ascent.

/// Fallback launch angle when the Shot carries no modeled value. A mid-iron
/// launch (~18°) is a safe neutral default.
const double fallbackLaunchAngleDeg = 18.0;

/// Rough apex estimate (feet) from carry distance, used when the Shot has no
/// modeled apex. Tour-ish ratio: 250 yd carry ≈ 105 ft apex.
double estimateApexFeet(double carryYards) => carryYards * 0.42;

/// Standard ease-out curve for the tracer draw animation (fast start,
/// smooth settle). t ∈ [0, 1].
double easeOutCubic(double t) {
  final x = t.clamp(0.0, 1.0);
  return 1 - math.pow(1 - x, 3).toDouble();
}

/// Cubic Bézier point at parameter t.
Offset _cubic(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
  final u = 1 - t;
  final a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t;
  return Offset(
    a * p0.dx + b * p1.dx + c * p2.dx + d * p3.dx,
    a * p0.dy + b * p1.dy + c * p2.dy + d * p3.dy,
  );
}

/// Hermite-ish smoothstep, used to shape the top-view lateral drift so the
/// ball curves away smoothly rather than sliding linearly.
double _smoothstep(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// Samples the side-view trajectory (see library docs for the segment plan).
///
/// [launchDeg]  launch angle above horizontal.
/// [apexFeet]   apex height in feet (converted to yards internally).
/// [carryYards] downrange distance where the ball first lands.
/// [totalYards] downrange distance after run-out (>= carry).
/// [samples]    points sampled per Bézier segment.
///
/// Returns points ordered launch → landing → end of run-out. The first
/// point is exactly the origin and the curve passes exactly through the
/// apex and the carry point.
List<Offset> sideViewTrajectory({
  required double launchDeg,
  required double apexFeet,
  required double carryYards,
  required double totalYards,
  int samples = 28,
}) {
  final carry = carryYards <= 0 ? 1.0 : carryYards;
  final total = math.max(totalYards, carry);
  final apexY = math.max(apexFeet / 3, 0.5); // feet -> yards, sane minimum
  final apexX = carry * 0.48; // apex roughly halfway out (slightly before)
  final launchSlope = math.tan(launchDeg * math.pi / 180);

  // Segment A: origin -> apex. Control point 1 sets the launch tangent;
  // control point 2 sits at the apex so the curve arrives flat.
  const a0 = Offset(0, 0);
  final a1 = Offset(apexX * 0.42, apexX * 0.42 * launchSlope);
  final a2 = Offset(apexX, apexY);
  final a3 = a2;

  // Segment B: apex -> carry. Control point 1 keeps the apex tangent flat;
  // control point 2 gives a descent roughly 1.5x steeper than the ground
  // distance implies (landing angle ≈ 56°), like a real ball flight.
  final b0 = a3;
  final b1 = Offset(apexX + (carry - apexX) * 0.3, apexY);
  final b2 = Offset(carry - apexY * 0.55, apexY * 0.92);
  final b3 = Offset(carry, 0);

  final pts = <Offset>[];
  for (var i = 0; i <= samples; i++) {
    pts.add(_cubic(a0, a1, a2, a3, i / samples));
  }
  for (var i = 1; i <= samples; i++) {
    pts.add(_cubic(b0, b1, b2, b3, i / samples));
  }
  // Run-out: a few straight points along the ground to [total].
  const runOutSamples = 6;
  for (var i = 1; i <= runOutSamples; i++) {
    final t = i / runOutSamples;
    pts.add(Offset(carry + (total - carry) * t, 0));
  }
  return pts;
}

/// Samples the top-view (overhead) path.
///
/// The lateral offset ramps from 0 at the tee to [offlineYards] by the
/// carry point (smoothstepped so it bows rather than slides), then holds
/// roughly constant through the run-out. Positive offline = right of target.
List<Offset> topViewTrajectory({
  required double carryYards,
  required double totalYards,
  required double offlineYards,
  int samples = 48,
}) {
  final carry = carryYards <= 0 ? 1.0 : carryYards;
  final total = math.max(totalYards, carry);
  final pts = <Offset>[];
  for (var i = 0; i <= samples; i++) {
    final d = total * i / samples;
    final s = _smoothstep((d / carry).clamp(0.0, 1.0));
    pts.add(Offset(d, offlineYards * s));
  }
  return pts;
}

/// The point on [trajectory] at animation [progress] (0..1) plus the
/// partially-drawn leading portion of the path. Used by the painters to
/// animate the tracer being drawn with a ball dot at its leading edge.
///
/// Returns null when progress <= 0 (nothing drawn yet).
({Offset ball, List<Offset> drawn})? leadingEdge(
  List<Offset> trajectory,
  double progress,
) {
  if (trajectory.isEmpty || progress <= 0) return null;
  final p = progress.clamp(0.0, 1.0);
  final pos = p * (trajectory.length - 1);
  final i = pos.floor();
  final t = pos - i;
  final last = trajectory.length - 1;
  final ball = i >= last
      ? trajectory[last]
      : Offset(
          trajectory[i].dx +
              (trajectory[i + 1].dx - trajectory[i].dx) * t,
          trajectory[i].dy +
              (trajectory[i + 1].dy - trajectory[i].dy) * t,
        );
  final drawn = trajectory.sublist(0, (i + 1).clamp(0, trajectory.length));
  return (ball: ball, drawn: drawn);
}
