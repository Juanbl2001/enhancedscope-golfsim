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
│  · shots: List<Shot>            (session shots, newest first)                  │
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

Sessions themselves stay in-memory by design until sqlite lands
(Phase 3).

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

## Why this shape

- **Mock-first**: the LM1 protocol is unknown until the device is
  sniffed (see `docs/BLE-CAPTURE.md`). The `ShotSource` seam means
  Phase 2 is a single new file + one swap, not a UI refactor.
- **No state package**: `SimStateScope` is a 20-line
  `InheritedNotifier` wrapper because the app has one store; a package would
  be ceremony.
- **Light persistence**: only user preferences (theme, units, hole)
  are persisted now; sessions are in-memory by design until
  units/sqlite land (Phase 3), and nothing in the UI assumes forever.
