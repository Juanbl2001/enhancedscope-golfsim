# JB GOLF — LM1 Simulator

A Trackman-style practice & simulator app for Android, built for the
**Shot Scope LM1** launch monitor (doppler radar: club speed, ball speed,
smash factor, carry, total distance) — with better data presentation,
dispersion mapping and ball-flight tracers than the stock app.

**Stack:** Flutter (Dart 3, Material 3, dark military-green UI). Zero
third-party dependencies in Phase 1 — the BLE driver is deliberately behind
an interface until the real payloads are captured.

## Quick start

```bash
export PATH="$HOME/flutter-sdk/bin:$PATH"   # local SDK, or your own
cd lm1_sim

flutter pub get
flutter run -d chrome        # quick PC testing (mock data)
flutter run                  # on a connected Android phone
flutter build apk --release  # distributable APK
```

First run: go to **Connect → Connect** (mock device), then fire shots from
**Range**. Explore **Field** (landing map + dispersion ellipse), **Tracer**
(animated ball flight), **Sessions** (stats, CSV export), and **Guide**
(how to use the app).

## Repository layout

```
shotscope-sim/
├── README.md              ← you are here
├── docs/
│   ├── ARCHITECTURE.md    system design, data model, key decisions
│   ├── ROADMAP.md         phases (mock → real BLE → sim modes)
│   └── BLE-CAPTURE.md     how to sniff LM1 payloads at Christmas (Phase 2)
└── lm1_sim/               the Flutter app
    ├── lib/
    │   ├── main.dart      app shell + 5-tab navigation
    │   ├── models/        Shot, ClubProfile (editable bag), ShotStats
    │   ├── shot_source/   ShotSource interface + MockShotSource
    │   ├── state/         SimState (app-wide state)
    │   ├── trajectory/    ball-flight geometry (pure functions)
    │   ├── screens/       range / field / tracer / sessions / connect
    │   ├── widgets/       reusable UI (tiles, tables, painters, logo)
    │   └── theme/         design tokens (AppColors, AppTheme)
    ├── android/           Android platform (gradle config tracked)
    ├── test/              widget tests
    └── pubspec.yaml       dependencies (flutter_blue_plus commented for Phase 2)
```

## The key design decision

Everything UI-side consumes the `ShotSource` interface:

```
LM1 hardware ──► BleShotSource ──┐
                                 ├──► ShotSource ──► SimState ──► UI
MockShotSource (now) ────────────┘
```

Phase 1 ships with `MockShotSource` (realistic per-club shot generation,
~12% mishit rate). When the LM1's BLE payloads are reverse-engineered, a
`BleShotSource` implementing the same interface is dropped in — zero UI
changes. See `docs/BLE-CAPTURE.md` for how we get there.

## Status

- ✅ **Phase 1** — full app on mock data (analyze clean, tests pass, APK builds)
- 🔜 **Phase 2** — sniff LM1 BLE payloads → `BleShotSource` with real data
- 💡 **Phase 3** — sessions persistence (sqlite), yards/meters wiring,
  course/sim mode

## Development notes

- Flutter SDK lives at `~/flutter-sdk` (a pinned stable clone; the snap
  flutter is outdated). `ANDROID_HOME` should point at `~/Android/Sdk`.
- Run `flutter analyze` (0 issues expected) and `flutter test` before
  committing.
- UI sits in a centered 760px column. Page titles use `AppType` in
  `lib/theme/app_theme.dart`. Settings that are not wired yet are disabled
  rather than fake.
- Platform folders (`android/`, `web/`) are tracked in git; `build/` and
  Dart tooling are ignored.
