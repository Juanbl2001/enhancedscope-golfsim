# Architecture

## Overview

A single-shell Flutter app with 6-tab bottom navigation
(Range · Field · Tracer · Sessions · Connect · Guide) and a left
settings drawer, driven by one app-state object and one pluggable data
source.

```
┌──────────────────────────── HomeShell (main.dart) ────────────────────────────┐
│  BrandLogo header (tap = open drawer) + IndexedStack of screens + NavigationBar│
└───────────────────────────────────────────────────────────────────────────────┘
        ▲ rebuild via SimStateScope (InheritedNotifier)
        │      ┌ AppDrawer (widgets/app_drawer.dart): theme picker,
        │      │ Light/Dark/System · Yards/Meters · shortcuts · version
┌───────┴────────────────────────────────────────────────────────────────────────┐
│ SimState (state/sim_state.dart)                                                │
│  · clubs: List<ClubProfile>      (editable bag: add/rename/remove)             │
│  · shots: List<Shot>            (session in progress, newest first)            │
│  · session: PracticeSession?    (saved to SQLite as shots arrive)              │
│  · selectedClubId, connection state, derived stats / shotsByClub               │
│  · themeMode: ThemeMode         (persisted via shared_preferences)             │
│  · useMeters: bool              (persisted; display-only, see units.dart)      │
│  · holeDesign: HoleDesign       (persisted; Field tab hole layout)              │
└───────────┬────────────────────────────────────────────────────────────────────┘
            │ subscribes to streams
┌───────────┴────────────────────────────────────────────────────────────────────┐
│ ShotSource (shot_source/shot_source.dart)  ← THE hardware seam                 │
│   Stream<Shot> shots · Stream<LmConnectionState> connectionState               │
│   start() / stop() / simulateShot(profile)                                     │
│   Implementations: MockShotSource (now) · BleShotSource (Phase 2)              │
└────────────────────────────────────────────────────────────────────────────────┘
```

## Persisted settings

`shared_preferences` stores three keys, all loaded asynchronously at
startup and written on change:

| Key | Field | Where it's set |
| --- | --- | --- |
| `themeMode` | `SimState.themeMode` | drawer (Light / Dark / System) |
| `useMeters` | `SimState.useMeters` | drawer (Yards / Meters) |
| `holeDesign` | `SimState.holeDesign` | Field tab "Customize hole" sheet |

Sessions are stored separately, in SQLite (see "Session storage and
upload" below).

## Data model (`models/`)

- **ClubProfile** (`shot.dart`): an editable club: stable `id`, mutable
  `label`, mock baselines (club speed, smash, launch, spin, carry, roll
  factor), `isCustom` flag. Stock bag built via `ClubProfile.builtIns()`;
  custom clubs are seeded from a carry estimate (`SimState.addClub`).
- **Shot** (`shot.dart`): one launch monitor reading. Measured:
  `ballSpeedMph`, `clubSpeedMph`, `carryYards`, `totalYards`. Modeled
  (the LM1 doesn't measure these): `modeledLaunchAngleDeg`,
  `modeledApexFeet`, `modeledSpinRpm`, `modeledOfflineYards` (landing
  miss, right positive), `modeledSideDeviationYards` (curvature).
  Carries a `clubId` + `clubLabel` snapshot so history survives club
  renames/removals.
- **ShotStats** (`shot.dart`): averages, best carry, carry σ, offline
  mean/σ (`lateralRadius` = ±1σ reach, used by the dispersion ellipse).
- **HoleDesign** (`hole_design.dart`): the Field tab's top-down hole:
  green distance, fairway width (a distance, drawn to scale), bunker placement. Plain
  serializable fields; persisted through SimState and consumed by the
  field painter.

## Units (`state/units.dart`)

Geometry and models stay in **yards** internally; only displayed
numbers/labels go through the `Units` helpers (`Units.dist`,
`Units.toDisplay`, `Units.unitLabel`), which take `useMeters` as an
argument. No screen converts distances by hand.

## Branding

The logo ball is one pre-rendered asset, `assets/ball.png`, the
header, drawer and Android launcher icons all reuse it (single source
of truth, no painter re-implementations). The "OpenGolf" wordmark is
bundled Poppins ExtraBold (SIL OFL; see `LICENSES-FONTS.md`).

## Tracer & field geometry (`trajectory/ball_flight.dart`)

Pure functions, "flight space" (yards), no Flutter types: side view is
two cubic Bézier segments (launch→apex→carry, descent steeper than
ascent) plus a ground run-out; top view adds a smoothstepped lateral
deviation. These are visual approximations. Swap in a real aerodynamic
integrator later without touching any painter. The Field tab maps the
same yards-space shots onto the `HoleDesign` canvas.

## Theming

All colors go through `theme/app_palette.dart`. `AppPalette` is a
`ThemeExtension` with two constants, `AppPalette.dark` and
`AppPalette.light`; `AppTheme.dark()` / `AppTheme.light()` install it.
Widgets read it with `final colors = context.colors;` and custom painters
take it as a constructor argument from their widget.

Roles: `accent` is for text, icons and outlines; `accentFill` with
`onAccent` is for solid fills (buttons, selected chips). In dark mode both
accents are the same lime. In light mode the fill stays lime and the text
accent darkens to olive, because lime text is unreadable on white.
Military-green dark palette: olive accent `#A8C64E`, green-cast dark
surfaces, orange `tracer` reserved for the ball flight.

Exceptions: the Field map and its shot dots keep fixed colors in both
themes, since the map itself does not change. No hex values elsewhere. A
hardcoded color outside the theme is a bug.

Distances are formatted in `state/units.dart`: `Units.dist` returns number
plus unit, `Units.value` returns the number alone for layouts that print
the unit separately. Mixing the two produces doubled units ("187 yd yds"),
which `test/units_display_test.dart` guards against.

## Session storage and upload

Shots are saved on the phone as they arrive, so a session survives the
app being closed. Nothing else is kept there for long: once a session is
on the computer, the phone lets it go.

**On the phone** (`lm1_sim/lib/storage/`, `models/session_bundle.dart`):

- `SessionDb` is a SQLite file in the app's private folder with two
  tables, `sessions` and `shots`. `SimState` writes each shot in a
  transaction as it arrives.
- A session runs from a first shot until it is ended: by tapping **End
  session** on Range, by the upload script, or automatically when the
  next shot comes more than 4 hours after the last one. On start the app
  reopens a session that is still in progress.
- `TransferBox` is one folder that adb can reach over USB, holding
  `pending.opengolf` (every ended session, as JSON) and `from-pc.json`
  (a command from the computer). The app handles a command only while it
  is in the foreground, and removes it only when the work is done, so
  "the file is gone" is a reliable signal that the pending file is
  current.
- An open session is never uploaded and never deleted, so shots still
  being played cannot be lost. The app refuses to delete any session
  that is not ended, whatever the command asks.

**On the computer** (`tools/opengolf/`, `webapp/`), plain Python with no
third-party packages:

- `python3 tools/opengolf.py upload` asks the phone to end the open
  session, pulls `pending.opengolf`, stores it, then acknowledges the
  sessions it stored so the phone deletes them. Each session is imported
  in its own transaction; a session is only acknowledged after it is
  committed on the computer. A damaged session is refused and stays on
  the phone. Each file is also kept as received under
  `received/` in the data folder.
- The computer's database is `~/.local/share/opengolf/sessions.db`
  (override with `OPENGOLF_DATA_DIR`): the same two tables, with times
  stored as text so the file reads well in any SQLite browser.
- `python3 tools/opengolf.py serve` shows the dashboard at
  `http://127.0.0.1:8765`. It listens on this computer only. The page is
  plain HTML, CSS and JavaScript with no build step.
- `export` writes everything to one file in the same bundle format, and
  `import` reads a bundle back, which covers backup and restore.

**The bundle** (`opengolf-sessions`, version 1) is JSON: a header, then
each ended session with its shots. Distances are yards, speeds mph, launch
degrees, apex feet, spin rpm. Both readers validate the whole file before
storing anything and refuse a version newer than they understand.

The bundle does not care where shots came from: each session carries
`source` (`mock` today, `lm1` once the BLE driver exists), so the same
pipeline carries real data later without changes.

## Why this shape

- **Mock-first**: the LM1 protocol is unknown until the device is
  sniffed (see `docs/BLE-CAPTURE.md`). The `ShotSource` seam means
  Phase 2 is a single new file + one swap, not a UI refactor.
- **No state package**: `SimStateScope` is a 20-line
  `InheritedNotifier` wrapper because the app has one store; a package would
  be ceremony.
- **Cable, not cloud**: sessions move phone to computer over USB with
  no account, server or network access. The phone stays small because
  it hands sessions over and deletes them once the computer confirms.
- **Preferences apart from data**: settings live in `shared_preferences`
  and shots in SQLite, so clearing one never touches the other.
