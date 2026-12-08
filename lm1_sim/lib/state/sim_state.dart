import 'dart:async';
import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/hole_design.dart';
import '../models/shot.dart';
import '../shot_source/mock_shot_source.dart';
import '../shot_source/shot_source.dart';

/// App-wide state: the active [ShotSource], the editable bag of clubs,
/// session shots, and the selected club.
/// Provided above MaterialApp via [SimStateScope]; screens access it with
/// `SimStateScope.of(context)`.
class SimState extends ChangeNotifier {
  SimState() {
    source = MockShotSource();
    _stateSub = source.connectionState.listen((s) {
      connection = s;
      notifyListeners();
    });
    _shotSub = source.shots.listen((shot) {
      shots.insert(0, shot);
      notifyListeners();
    });
    clubs = ClubProfile.builtIns();
    selectedClubId = clubs.first.id;
    loadUseMeters();
    loadHoleDesign();
  }

  late final ShotSource source;
  LmConnectionState connection = LmConnectionState.disconnected;

  /// Appearance: Light / Dark / System. Defaults to system, persisted.
  ThemeMode themeMode = ThemeMode.system;

  /// Distance units: false = yards (default), true = meters. Persisted.
  /// Models/geometry stay in yards; display sites convert via [Units].
  bool useMeters = false;

  /// FIELD tab hole geometry (green distance, fairway width, dogleg,
  /// bunkers). Persisted as one JSON string under 'holeDesign'.
  HoleDesign holeDesign = HoleDesign.defaults;

  /// The user's bag — built-ins plus custom clubs; editable (rename,
  /// add, remove). Mutate through the helpers below so listeners rebuild.
  late final List<ClubProfile> clubs;

  String selectedClubId = '';

  /// All shots of the current session, newest first.
  final List<Shot> shots = [];

  /// True when a real BLE LM1 driver is wired in (Phase 2).
  bool get isLiveHardware => false;

  /// Tab index requested by a widget (e.g. the Range banner); HomeShell
  /// applies it and calls [consumePendingTab].
  int? pendingTab;

  void openTab(int index) {
    pendingTab = index;
    notifyListeners();
  }

  void consumePendingTab() {
    pendingTab = null;
  }

  // ---- Club access ----

  ClubProfile? clubById(String id) {
    for (final c in clubs) {
      if (c.id == id) return c;
    }
    return null;
  }

  ClubProfile get selectedClub =>
      clubById(selectedClubId) ?? clubs.first;

  void selectClub(String id) {
    selectedClubId = id;
    notifyListeners();
  }

  /// Adds a custom club with a name and optional baseline carry (yards);
  /// sensible speed/smash/launch baselines are derived from the carry so
  /// the user only needs a distance estimate.
  ClubProfile addClub(String label, {double? carryYards}) {
    final nearest = _nearestBaseline(carryYards ?? 140);
    final profile = ClubProfile(
      id: ClubProfile.custom(label),
      label: label,
      clubSpeedMph: nearest.clubSpeedMph,
      smash: nearest.smash,
      launchDeg: nearest.launchDeg,
      spinRpm: nearest.spinRpm,
      carryYards: carryYards ?? nearest.carryYards,
      rollFactor: nearest.rollFactor,
      isCustom: true,
    );
    clubs.add(profile);
    selectedClubId = profile.id;
    notifyListeners();
    return profile;
  }

  void renameClub(String id, String label) {
    final club = clubById(id);
    if (club == null || label.trim().isEmpty) return;
    club.label = label.trim();
    notifyListeners();
  }

  /// Removes a club (any club can be removed). Shots taken with it keep
  /// their label snapshot. Returns true if removed.
  bool removeClub(String id) {
    final before = clubs.length;
    clubs.removeWhere((c) => c.id == id);
    final removed = clubs.length < before;
    if (!removed) return false;
    if (selectedClubId == id) {
      selectedClubId = clubs.isNotEmpty ? clubs.first.id : '';
    }
    notifyListeners();
    return true;
  }

  // ---- Shots ----

  /// Shots for the selected club only (dashboard/table default view).
  List<Shot> get selectedClubShots =>
      shots.where((s) => s.clubId == selectedClubId).toList();

  /// Shots grouped per club id, in bag order.
  Map<String, List<Shot>> get shotsByClub {
    final map = <String, List<Shot>>{};
    for (final shot in shots) {
      map.putIfAbsent(shot.clubId, () => []).add(shot);
    }
    return map;
  }

  ShotStats get stats => ShotStats.compute(selectedClubShots);
  ShotStats get allStats => ShotStats.compute(shots);

  Future<void> connect() => source.start();
  Future<void> disconnect() => source.stop();
  Future<void> hitShot() => source.simulateShot(selectedClub);

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    notifyListeners();
    _persistThemeMode(mode);
  }

  void _persistThemeMode(ThemeMode mode) {
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('themeMode', mode.name);
    });
  }

  void setUseMeters(bool v) {
    useMeters = v;
    notifyListeners();
    SharedPreferences.getInstance().then((p) => p.setBool('useMeters', v));
  }

  void loadUseMeters() {
    SharedPreferences.getInstance().then((p) {
      final v = p.getBool('useMeters');
      if (v != null && v != useMeters) {
        useMeters = v;
        notifyListeners();
      }
    });
  }

  void setHoleDesign(HoleDesign design) {
    holeDesign = design;
    notifyListeners();
    _persistHoleDesign(design);
  }

  void _persistHoleDesign(HoleDesign design) {
    SharedPreferences.getInstance().then(
        (p) => p.setString('holeDesign', jsonEncode(design.toJson())));
  }

  /// Restores the persisted hole design; corrupt/missing data keeps the
  /// defaults.
  void loadHoleDesign() {
    SharedPreferences.getInstance().then((p) {
      final raw = p.getString('holeDesign');
      if (raw == null) return;
      try {
        final design =
            HoleDesign.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        if (design != holeDesign) {
          holeDesign = design;
          notifyListeners();
        }
      } catch (_) {
        // Corrupt JSON — keep the defaults.
      }
    });
  }

  void loadThemeMode() {
    SharedPreferences.getInstance().then((prefs) {
      final name = prefs.getString('themeMode');
      final mode = ThemeMode.values
          .where((m) => m.name == name)
          .firstOrNull;
      if (mode != null && mode != themeMode) {
        themeMode = mode;
        notifyListeners();
      }
    });
  }

  void clearSession() {
    shots.clear();
    notifyListeners();
  }

  /// Closest built-in baseline to a target carry — used to seed custom
  /// clubs from just a distance estimate.
  ClubProfile _nearestBaseline(double carry) {
    ClubProfile best = clubs.first;
    double bestDiff = double.infinity;
    for (final c in clubs) {
      final diff = (c.carryYards - carry).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        best = c;
      }
    }
    return best;
  }

  @override
  void dispose() {
    _stateSub.cancel();
    _shotSub.cancel();
    super.dispose();
  }

  late final StreamSubscription<LmConnectionState> _stateSub;
  late final StreamSubscription<Shot> _shotSub;
}

/// Minimal InheritedProvider (avoids pulling in `provider` package).
class SimStateScope extends InheritedNotifier<SimState> {
  const SimStateScope({
    super.key,
    required SimState super.notifier,
    required super.child,
  });

  static SimState of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<SimStateScope>();
    assert(scope != null, 'SimStateScope not found above this widget');
    return scope!.notifier!;
  }
}
