# Sniffing the Shot Scope LM1 over BLE (Phase 2 prep)

Goal: capture the LM1's bluetooth payloads and correlate them to known shot
results, so we can implement `BleShotSource` (the `ShotSource` seam already
exists, so nothing else changes).

## Setup (on your Android phone)

1. Install **nRF Connect for Mobile** (Nordic Semiconductor) from Play Store.
2. On the LM1, turn Bluetooth on (per the user guide).
3. In nRF Connect: **Scan** → find the LM1 (note the advertised name and MAC).

## Capture procedure (do this at the sim, ~15 min)

1. **Log raw packets first, ask questions later.** In nRF Connect, tap
   *Connect* next to the LM1. Note every service + characteristic UUID shown.
2. Subscribe to **every** notifiable characteristic (tap the
   triple-down-arrow "enable notifications" for each).
3. In the log view, start a session log (bottom icon). This saves a
   timestamped file of all GATT events.
4. Hit **10 balls with the 7 iron**, pausing ~3 s between shots. Note the
   club speed / ball speed / carry the stock Shot Scope app shows for each
   (or take a photo of its screen per shot).
5. Hit **10 balls with the driver** the same way.
6. Stop the log and export/share it. That file is the goldmine.

## What we'll do with it

- Align notification bursts to shots (10 7i + 10 driver = pattern recognition).
- Decode little-endian fields: speeds likely ×100 or ×10 fixed-point ints;
  distances likely cm/m units; smash may not be transmitted (derived).
- If payloads are encrypted/opaque, fall back to: does the LM1 have an
  official API? Is it a rebadged unit with a known protocol? (check FCC ID /
  teardowns).
- Implement `lib/shot_source/ble_shot_source.dart` with `flutter_blue_plus`
  (already stubbed in `pubspec.yaml`), map parsed values into `Shot`, and
  flip `SimState` to use it. Modeled metrics (`modeled*`) stay as fallbacks.

## Fallback data path (if BLE resists)

The official app or LM1 may support CSV export or session sync. If so,
an `ImportedSessionSource` that parses those files gets us 90% of the value
without live BLE.
