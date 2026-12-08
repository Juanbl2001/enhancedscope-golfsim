# LM1 Simulator — Project Plan

A Trackman-style practice/simulator Android app for the **Shot Scope LM1** launch
monitor (doppler radar; measures club speed, ball speed, smash factor, carry, total).

Stack: **Flutter** (Dart 3, Material 3, dark theme). SDK: `/home/juanbellon/flutter-sdk`.

## Architecture

```
lib/
  models/shot.dart          Shot, Club, ShotStats
  shot_source/
    shot_source.dart        THE seam between hardware and app
    mock_shot_source.dart   realistic per-club shot generator (Phase 1)
  state/sim_state.dart      app state: shots, selected club, connection
  trajectory/               ball-flight geometry for the tracer
  theme/app_theme.dart      dark Trackman-ish tokens
  screens/                  range / tracer / sessions / connect
  widgets/
```

Key idea: everything UI-side consumes the `ShotSource` interface. When the real
LM1 BLE protocol is reverse-engineered, a `BleShotSource` implementing the same
interface is dropped in — zero UI changes.

## Phases

- **Phase 1 (now, mock data)** — full app UI with MockShotSource: Range dashboard,
  animated tracer (side + top view), session stats/charts/CSV, connect screen stub.
- **Phase 2 (Christmas, real payloads)** — sniff LM1 BLE with nRF Connect (Android):
  pair the device, log notification payloads while hitting balls, correlate packets
  to shot results, then implement `BleShotSource` (likely add `flutter_blue_plus`)
  and parse into `Shot`. Modeled metrics (launch/apex/spin) become optional.
- **Phase 3 (later)** — units conversion, sessions persistence (sqlite), course/sim
  mode, optional cloud backup.

## Build & run

```bash
export PATH="$HOME/flutter-sdk/bin:$PATH"
cd lm1_sim
flutter devices            # plug in Android phone w/ USB debugging
flutter run
```

## Useful facts

- LM1: $199 doppler radar; official app is minimal — this app aims to beat it.
- No public reverse-engineered BLE protocol exists yet (checked Dec 2026).
- Metrics marked `modeled*` in `Shot` are in-app estimates, not LM1 measurements.
