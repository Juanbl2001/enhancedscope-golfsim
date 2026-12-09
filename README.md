# OpenGolf: Shot Scope LM1 practice board

A practice and simulator UI for the **Shot Scope LM1** launch monitor
(doppler radar: club speed, ball speed, smash factor, carry, total
distance). It presents the LM1's numbers with better dashboards, landing
maps, animated ball-flight tracers and per-session stats than the stock
app, and works on phones. Sessions are saved on the phone and move to
a computer over USB, where a local web dashboard shows them. Phase 1
runs on realistic mock data. The real BLE driver drops in later behind the
`ShotSource` interface without touching the UI.

Built with Flutter (Dart 3, Material 3), a military-green dark theme
plus a light theme, and no state-management package.

## Quick start

The Flutter SDK lives at `~/flutter-sdk` (a pinned stable clone; the
snap flutter is outdated). `ANDROID_HOME` should point at `~/Android/Sdk`.

```bash
export PATH="$HOME/flutter-sdk/bin:$PATH"
export ANDROID_HOME="$HOME/Android/Sdk"
cd lm1_sim

flutter pub get
flutter run -d chrome        # quick PC testing (mock data)
```

For a phone:

```bash
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

(or `flutter run` directly on a connected device with USB debugging.)

## Move sessions to your computer

Every shot is saved on the phone as you hit it. Tap **End session** on
Range when you finish practicing. To keep the phone tidy, hand the
sessions over to a computer:

```bash
# 1. Plug the phone in by USB (USB debugging on) and unlock it.
python3 tools/opengolf.py upload     # copies every ended session, then
                                     # removes them from the phone

# 2. Look at them.
python3 tools/opengolf.py serve      # opens the dashboard
```

`upload` needs only Python and `adb` (set `ANDROID_HOME` if `adb` is not
on the path). Nothing is installed and nothing uses the network. The
sessions land in `~/.local/share/opengolf/sessions.db`, a plain SQLite
file; `python3 tools/opengolf.py export backup.opengolf` saves a copy
and `import` reads one back.

First run: open the drawer with the header logo, pick a theme and
distance units, then go to **Connect → Connect** (mock device) and fire
shots from **Range**.

## The six tabs

| Tab | What it shows |
| --- | --- |
| **Range** | Launch-monitor dashboard for the selected club: live shot metrics, target line and session table. |
| **Field** | Top-down golf hole (striped fairway, rough, bunkers, green with flag) with your shots plotted on it; the hole is customizable (green distance, fairway width in yards or meters, bunkers). |
| **Tracer** | Animated ball flight, side and top view, per shot. |
| **Sessions** | Session stats per club: averages, best carry, dispersion, carry trend chart, CSV export, and how many earlier sessions are waiting on the phone. |
| **Connect** | Device connection status and the mock-source controls (Phase 2: real BLE). |
| **Guide** | In-app user guide for the whole app. |

## Repository layout

```
shotscope-sim/
├── README.md                 ← you are here
├── LICENSES-FONTS.md         bundled font licenses (SIL OFL)
├── docs/
│   ├── ARCHITECTURE.md       system design, data model, key decisions
│   ├── ROADMAP.md            phases (mock → real BLE → sim modes)
│   └── BLE-CAPTURE.md        how to sniff LM1 payloads (Phase 2)
├── tools/                    the desktop side (Python, nothing to install)
│   ├── opengolf.py           upload / import / list / serve / export
│   ├── opengolf/             store.py (SQLite), phone.py (USB), server.py
│   └── tests/                run: python3 -m unittest discover -s tools/tests
├── webapp/                   the dashboard page (plain HTML, CSS, JavaScript)
└── lm1_sim/                  the Flutter app
    ├── assets/
    │   ├── ball.png       logo ball, the single source of truth
    │   │                     (same art as the launcher icons)
    │   └── fonts/Poppins-ExtraBold.ttf   wordmark font (SIL OFL)
    ├── lib/
    │   ├── main.dart         app shell + 6-tab navigation + drawer
    │   ├── models/           Shot, ClubProfile, ShotStats, hole design,
    │   │                     sessions and the bundle sent to the computer
    │   ├── shot_source/      ShotSource interface + MockShotSource
    │   ├── state/            SimState (app-wide state, persisted bits),
    │   │                     units.dart (yards/meters display helpers)
    │   ├── storage/          session database (SQLite) + USB transfer box
    │   ├── trajectory/       ball-flight geometry (pure functions)
    │   ├── screens/          range / field / tracer / sessions / connect / guide
    │   ├── widgets/          reusable UI (tiles, tables, painters, drawer, logo)
    │   └── theme/            design tokens (AppPalette, AppTheme)
    ├── android/              Android platform (gradle config tracked)
    ├── test/                 widget tests
    └── pubspec.yaml          deps: lucide_icons_flutter, shared_preferences
                              (flutter_blue_plus commented for Phase 2)
```

## Design notes

- **Theme**: every color and style comes from the palette in
  `lib/theme/app_palette.dart`. Each theme carries its own `AppPalette`
  (dark and light) and widgets read it with `context.colors`; painters
  receive it from their widget. The dark palette is military green: olive
  accent `#A8C64E`, green-cast near-black surfaces, orange reserved for
  the tracer. The light palette keeps the lime for fills (buttons,
  selected chips) and uses a darker olive for text and icons, so both stay
  readable on white. A hardcoded color outside the theme is a bug, except
  on the Field map, which keeps fixed desert and shot colors in both
  themes. The user picks Light / Dark / System in the drawer; the choice
  is persisted with `shared_preferences`.
- **Logo**: the ball is a single pre-rendered asset,
  `assets/ball.png` (a golf-ball photo with the "JB" monogram). The
  header, drawer and launcher icons all reuse that one image; the
  "OpenGolf" wordmark is set in Poppins ExtraBold.
- **Units**: geometry and the data model stay in yards internally;
  only display goes through `lib/state/units.dart` (`Units.dist`,
  `Units.toDisplay`). The Yards/Meters toggle in the drawer converts
  every screen and persists.
- **Data seam**: everything UI-side consumes the `ShotSource`
  interface:

  ```
  LM1 hardware ──► BleShotSource ──┐
                                   ├──► ShotSource ──► SimState ──► UI
  MockShotSource (now) ────────────┘
  ```

  Phase 1 ships `MockShotSource` (realistic per-club shot generation,
  ~12% mishit rate). Once the LM1's BLE payloads are reverse-engineered,
  a `BleShotSource` implementing the same interface is dropped in, with
  zero UI changes. See `docs/BLE-CAPTURE.md`.

## Fonts & licenses

The only bundled font is **Poppins ExtraBold**
(`lm1_sim/assets/fonts/Poppins-ExtraBold.ttf`, from Google Fonts),
licensed under the SIL Open Font License 1.1, so it is free for commercial use.
License text and attribution: [`LICENSES-FONTS.md`](LICENSES-FONTS.md).

## Status

Phase 1 (full app on mock data: six tabs, themes, units, customizable
hole) is done, and so is moving sessions to a computer: they are saved
on the phone, uploaded over USB and shown in a local dashboard. The
upload path has been tested against a stand-in phone, not yet against a
real one over a cable. See [`docs/ROADMAP.md`](docs/ROADMAP.md) for
what's next. Phase 2 is the real BLE payloads via `BleShotSource`.
