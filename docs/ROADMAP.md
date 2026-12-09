# OpenGolf: Project Plan

A practice/simulator app for the **Shot Scope LM1** launch monitor
(doppler radar; measures club speed, ball speed, smash factor, carry,
total distance), aiming to present the data better than the stock app.

Stack: **Flutter** (Dart 3, Material 3, military-green dark theme + a
light theme). SDK: `~/flutter-sdk`, `ANDROID_HOME=~/Android/Sdk`.
Full design: `docs/ARCHITECTURE.md`.

## Architecture snapshot

```
lib/
  models/shot.dart           Shot, ClubProfile, ShotStats
  models/hole_design.dart    Field tab hole layout (customizable, persisted)
  shot_source/
    shot_source.dart         THE seam between hardware and app
    mock_shot_source.dart    realistic per-club shot generator (Phase 1)
  state/sim_state.dart       app state: the session in progress, club,
                             connection, theme, units, hole design
  storage/                   session database (SQLite) + transfer box
  state/units.dart           yards↔meters display conversion
  trajectory/                ball-flight geometry for the tracer
  theme/app_theme.dart       dark + light tokens
  screens/                   range / field / tracer / sessions / connect / guide
  widgets/                   drawer, painters, tables, logo
```

Key idea: everything UI-side consumes the `ShotSource` interface. When
the real LM1 BLE protocol is reverse-engineered, a `BleShotSource`
implementing the same interface is dropped in, with zero UI changes.

## Phases

- **Phase 1 (done, mock data)**: full app UI with MockShotSource:
  - Six tabs: Range dashboard, Field landing map (now a customizable
    top-down hole: green distance, fairway width, bunkers),
    animated tracer (side + top view), session stats/charts/CSV,
    connect screen, in-app guide.
  - Brand drawer (opens from the header logo): Light/Dark/System theme
    picker and Yards/Meters toggle, both persisted via
    shared_preferences; units are converted across every screen.
  - JB branding: pre-rendered ball asset (`assets/ball.png`) reused
    as the launcher icon; Poppins ExtraBold wordmark.
- **Sessions on the computer (done)**: shots are saved on the phone as
  they arrive. `python3 tools/opengolf.py upload` moves ended sessions
  over USB into a database on the computer and the phone then deletes
  them. `python3 tools/opengolf.py serve` opens a local dashboard
  (`webapp/`) with per-club stats, carry trend, progress by session and
  a landing pattern. The same path will carry real LM1 shots.
- **Phase 2 (Christmas, real payloads)**: sniff LM1 BLE with nRF
  Connect (Android): pair the device, log notification payloads while
  hitting balls, correlate packets to shot results, then implement
  `BleShotSource` (likely `flutter_blue_plus`) and parse into `Shot`.
  Modeled metrics (launch/apex/spin) become optional. See
  `docs/BLE-CAPTURE.md` is unchanged.
- **Nice to have**: a bent fairway (dogleg) option for the Field
  hole. An early attempt drew corners and overflowed the card, so it was
  removed rather than shipped half finished.
- **Phase 3 (later)**: course/sim modes, optional cloud backup, more
  history on the phone itself.

## Build & run

```bash
export PATH="$HOME/flutter-sdk/bin:$PATH"
export ANDROID_HOME="$HOME/Android/Sdk"
cd lm1_sim
flutter pub get
flutter run -d chrome      # PC
flutter build apk --release  # phone (adb install)
```

For the desktop tools: `python3 -m unittest discover -s tools/tests`.

Run `flutter analyze`, `flutter test` and the Python tests before
committing.

## Useful facts

- LM1: $199 doppler radar; official app is minimal. This app aims to
  beat it.
- No public reverse-engineered BLE protocol exists yet (checked
  Dec 2026).
- Metrics marked `modeled*` in `Shot` are in-app estimates, not LM1
  measurements.
