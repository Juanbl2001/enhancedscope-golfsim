import '../models/shot.dart';

/// Lifecycle state of the launch monitor link.
enum LmConnectionState {
  disconnected,
  scanning,
  connecting,
  connected,
}

/// The single seam between the LM1 hardware (or a mock) and the app.
///
/// Phase 1: [MockShotSource] emits realistic shots.
/// Phase 2: `BleShotSource` parses real LM1 BLE notification payloads and
/// implements this same interface — no UI changes required.
abstract class ShotSource {
  String get name;

  /// Emits each new shot as the launch monitor registers it.
  Stream<Shot> get shots;

  /// Connection lifecycle.
  Stream<LmConnectionState> get connectionState;
  LmConnectionState get state;

  Future<void> start();
  Future<void> stop();

  /// Fire a shot now for the given club profile (mock + manual test shots).
  Future<void> simulateShot(ClubProfile profile);
}
