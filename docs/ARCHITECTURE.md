# Architecture

## Overview

A single-screen Flutter app (5-tab bottom navigation: Range · Field ·
Tracer · Sessions · Connect) driven by one app-state object and one
pluggable data source.

```
┌───────────────────────────── HomeShell (main.dart) ─────────────────────────┐
│  BrandLogo header + IndexedStack of screens + NavigationBar                 │
└─────────────────────────────────────────────────────────────────────────────┘
                    ▲ rebuild via SimStateScope (InheritedNotifier)
┌───────────────────┴─────────────────────────────────────────────────────────┐
│ SimState (state/sim_state.dart)                                             │
│  · clubs: List<ClubProfile>  (editable bag: add/rename/remove)              │
│  · shots: List<Shot>         (session shots, newest first)                  │
│  · selectedClubId, connection state, derived stats / shotsByClub            │
└───────────────────┬─────────────────────────────────────────────────────────┘
                    │ subscribes to streams
┌───────────────────┴─────────────────────────────────────────────────────────┐
│ ShotSource (shot_source/shot_source.dart)  ← THE hardware seam              │
│   Stream<Shot> shots · Stream<LmConnectionState> connectionState            │
│   start() / stop() / simulateShot(profile)                                  │
│   Implementations: MockShotSource (now) · BleShotSource (Phase 2)           │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Data model (`models/shot.dart`)

- **ClubProfile** — an editable club: stable `id`, mutable `label`, mock
  baselines (club speed, smash, launch, spin, carry, roll factor),
  `isCustom` flag. Stock bag built via `ClubProfile.builtIns()`; custom
  clubs are seeded from a carry estimate (`SimState.addClub`).
- **Shot** — one launch monitor reading. Measured: `ballSpeedMph`,
  `clubSpeedMph`, `carryYards`, `totalYards`. Modeled (LM1 doesn't measure
  these): `modeledLaunchAngleDeg`, `modeledApexFeet`, `modeledSpinRpm`,
  `modeledOfflineYards` (landing miss, right positive),
  `modeledSideDeviationYards` (curvature). Carries `clubId` + `clubLabel`
  snapshot so history survives club renames/removals.
- **ShotStats** — averages, best carry, carry σ, offline mean/σ
  (`lateralRadius` = ±1σ reach, used by the dispersion ellipse).

## Tracer & field geometry (`trajectory/ball_flight.dart`)

Pure functions, "flight space" (yards), no Flutter types: side view is two
cubic Bézier segments (launch→apex→carry, descent steeper than ascent) plus
a ground run-out; top view adds a smoothstepped lateral deviation. These
are visual approximations — swap in a real aerodynamic integrator later
without touching any painter.

## Theming

All colors/typography go through `theme/app_theme.dart` tokens
(`AppColors`, `AppTheme.dark()`). Military-green palette: olive accent
`#A8C64E`, green-cast dark surfaces, orange `tracer` reserved for the ball
flight. No hex values elsewhere — a hardcoded color outside the theme is a
bug.

## Why this shape

- **Mock-first**: the LM1 protocol is unknown until the device is sniffed
  (see `docs/BLE-CAPTURE.md`). The `ShotSource` seam means Phase 2 is a
  single new file + one swap, not a UI refactor.
- **No state package**: `SimStateScope` is a 20-line `InheritedNotifier`
  wrapper — the app has one store; a package would be ceremony.
- **No persistence yet** (Phase 3): sessions are in-memory by design until
  units/sqlite land; nothing in the UI assumes forever.
