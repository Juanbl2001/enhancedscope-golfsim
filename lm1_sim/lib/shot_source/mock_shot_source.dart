import 'dart:async';
import 'dart:math';

import '../models/shot.dart';
import 'shot_source.dart';

/// Emits realistic shots per club profile so the whole app can be built and
/// demoed before the LM1's BLE payloads are sniffed (Phase 2).
///
/// Ranges derive from each [ClubProfile]'s baselines (typical amateur
/// figures consistent with LM1 doppler outputs: club speed, ball speed,
/// smash, carry, total).
class MockShotSource implements ShotSource {
  MockShotSource({this.delay = const Duration(milliseconds: 400)});

  final Duration delay;
  final _rng = Random();

  final _shots = StreamController<Shot>.broadcast();
  final _state = StreamController<LmConnectionState>.broadcast();
  LmConnectionState _currentState = LmConnectionState.disconnected;

  @override
  String get name => 'LM1 (mock)';

  @override
  Stream<Shot> get shots => _shots.stream;

  @override
  Stream<LmConnectionState> get connectionState => _state.stream;

  @override
  LmConnectionState get state => _currentState;

  void _setState(LmConnectionState s) {
    _currentState = s;
    _state.add(s);
  }

  @override
  Future<void> start() async {
    _setState(LmConnectionState.scanning);
    await Future.delayed(const Duration(milliseconds: 900));
    _setState(LmConnectionState.connecting);
    await Future.delayed(const Duration(milliseconds: 700));
    _setState(LmConnectionState.connected);
  }

  @override
  Future<void> stop() async {
    _setState(LmConnectionState.disconnected);
  }

  @override
  Future<void> simulateShot(ClubProfile profile) async {
    await Future.delayed(delay);
    if (_currentState != LmConnectionState.connected) return;
    _shots.add(_generate(profile));
  }

  Shot _generate(ClubProfile profile) {
    // Skilled-ish amateur with variance; occasional mishit.
    final mishit = _rng.nextDouble() < 0.12;
    final strikeQuality = mishit
        ? 0.80 + _rng.nextDouble() * 0.10
        : 0.94 + _rng.nextDouble() * 0.08;

    final clubSpeed = profile.clubSpeedMph * (0.94 + _rng.nextDouble() * 0.10);
    final smash = min(1.52, profile.smash * strikeQuality);
    final ballSpeed = clubSpeed * smash;

    // Launch angle + spin from club baselines, then carry approximated from
    // ball speed & launch (coarse but plausible; modeled metrics only).
    final launch =
        profile.launchDeg * (0.9 + _rng.nextDouble() * 0.2);
    final spin = profile.spinRpm * (0.85 + _rng.nextDouble() * 0.3);
    final idealCarry = profile.carryYards *
        (ballSpeed / (profile.clubSpeedMph * profile.smash));
    final carry = idealCarry * (0.97 + _rng.nextDouble() * 0.06);
    final total =
        carry * profile.rollFactor * (0.98 + _rng.nextDouble() * 0.04);
    // Landing miss: slight fade/draw bias + distance-scaled scatter.
    final offline =
        ((_rng.nextDouble() - 0.45) + (_rng.nextDouble() - 0.5)) *
            carry *
            0.06;
    // Curvature at apex: opposite-ish sign, smaller magnitude.
    final sideDeviation = offline * (0.3 + _rng.nextDouble() * 0.6) +
        (_rng.nextDouble() - 0.5) * carry * 0.015;
    final apex = carry * 3.2 * (launch / 40).clamp(0.4, 1.6);

    return Shot(
      id: Shot.newId(),
      timestamp: DateTime.now(),
      clubId: profile.id,
      clubLabel: profile.label,
      ballSpeedMph: ballSpeed,
      clubSpeedMph: clubSpeed,
      carryYards: carry,
      totalYards: total,
      modeledLaunchAngleDeg: launch,
      modeledApexFeet: apex,
      modeledSpinRpm: spin,
      modeledOfflineYards: offline,
      modeledSideDeviationYards: sideDeviation,
      isMock: true,
    );
  }
}
