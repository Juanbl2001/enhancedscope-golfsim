import 'dart:async';
import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;

import '../models/hole_design.dart';
import '../models/session_bundle.dart';
import '../models/shot.dart';
import '../shot_source/mock_shot_source.dart';
import '../shot_source/shot_source.dart';
import '../storage/session_db.dart';
import '../storage/transfer_box.dart';

/// App-wide state: the active [ShotSource], the editable bag of clubs,
/// the session in progress, and the selected club.
///
/// Shots are saved to the phone's session database as they arrive, so a
/// session survives the app being closed. Ended sessions stay on the phone
/// until the PC upload script confirms it has stored them (see
/// [syncWithPc]).
///
/// Provided above MaterialApp via [SimStateScope]; screens access it with
/// `SimStateScope.of(context)`.
class SimState extends ChangeNotifier {
  SimState() {
    source = MockShotSource();
    _stateSub = source.connectionState.listen((s) {
      connection = s;
      notifyListeners();
    });
    _shotSub = source.shots.listen(_onShot);
    clubs = ClubProfile.builtIns();
    selectedClubId = clubs.first.id;
    _storageReady = _initStorage();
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

  /// FIELD tab hole geometry (green distance, fairway width,
  /// bunkers). Persisted as one JSON string under 'holeDesign'.
  HoleDesign holeDesign = HoleDesign.defaults;

  /// The user's bag — built-ins plus custom clubs; editable (rename,
  /// add, remove). Mutate through the helpers below so listeners rebuild.
  late final List<ClubProfile> clubs;

  String selectedClubId = '';

  /// Shots of the session in progress, newest first. Empty when no
  /// session is open.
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

  // ---- Session storage ----

  /// The phone's session database, or null where SQLite is unavailable
  /// (the browser build). Nothing is saved then.
  SessionDb? _db;

  /// The folder the PC upload script reads and writes over USB.
  TransferBox? _box;

  /// Completes when the database has been opened and the session that was
  /// in progress (if any) restored.
  late final Future<void> _storageReady;

  /// The session new shots belong to. Null until the first shot.
  PracticeSession? _session;

  /// Time of the latest shot, used to tell visits apart.
  DateTime? _lastShotAt;

  /// Shots received but not yet written to the database, oldest first.
  final List<(PracticeSession, Shot)> _unsaved = [];
  bool _writing = false;

  /// Ended sessions still on this phone, waiting for the upload script.
  int pendingSessionCount = 0;
  int pendingShotCount = 0;

  Timer? _bundleTimer;
  bool _syncing = false;

  /// The session in progress, if any.
  PracticeSession? get session => _session;

  String get _sessionSource =>
      isLiveHardware ? SessionSource.lm1 : SessionSource.mock;

  Future<void> _initStorage() async {
    if (kIsWeb) return;
    try {
      final support = await appSupportPath();
      final box = await openTransferBox();
      if (support == null || box == null) return;
      _db = await SessionDb.open(
          databaseFactory, p.join(support, SessionDb.fileName));
      _box = box;
    } catch (_) {
      // No usable storage on this platform: run without saving sessions.
      _db = null;
      _box = null;
      return;
    }
    await _restoreOpenSession();
    await _writePending();
  }

  /// Reopens the session that was in progress when the app was last used,
  /// unless it has gone stale (see [PracticeSession.maxIdle]).
  Future<void> _restoreOpenSession() async {
    final record = await _db!.openRecord();
    if (record == null) return;
    final last =
        record.shots.lastOrNull?.timestamp ?? record.session.startedAt;
    if (DateTime.now().toUtc().difference(last) > PracticeSession.maxIdle) {
      await _db!.endSession(record.session.id, last);
      return;
    }
    _session = record.session;
    _lastShotAt = last;
    shots
      ..clear()
      ..addAll(record.shots.reversed);
    notifyListeners();
  }

  void _onShot(Shot shot) {
    final at = shot.timestamp.toUtc();
    final last = _lastShotAt;
    if (_session != null &&
        last != null &&
        at.difference(last) > PracticeSession.maxIdle) {
      // A new visit to the range: the previous session ended with its
      // last shot.
      _endSessionInDb(_session!, last);
      _session = null;
      shots.clear();
    }
    final session = _session ??= PracticeSession(
        id: PracticeSession.newId(), startedAt: at, source: _sessionSource);
    _lastShotAt = at;
    _unsaved.add((session, shot));
    shots.insert(0, shot);
    notifyListeners();
    _writeUnsaved();
  }

  /// Writes every queued shot. Calls that overlap join the running write.
  Future<void> _writeUnsaved() async {
    if (_writing) return;
    _writing = true;
    try {
      await _storageReady;
      final db = _db;
      while (_unsaved.isNotEmpty) {
        final (session, shot) = _unsaved.removeAt(0);
        if (db != null) await db.insertShot(session, shot);
      }
    } finally {
      _writing = false;
    }
    _schedulePendingBundle();
  }

  Future<void> _endSessionInDb(PracticeSession session, DateTime at) async {
    await _storageReady;
    await _db?.endSession(session.id, at);
  }

  /// Ends the session in progress. Its shots stay saved on this phone
  /// until the PC has stored them; nothing is thrown away.
  Future<void> endSession() async {
    final session = _session;
    _session = null;
    _lastShotAt = null;
    shots.clear();
    notifyListeners();
    if (session == null) return;
    await _storageReady;
    await _db?.endSession(session.id, DateTime.now().toUtc());
    await _writePending();
  }

  /// Rewrites the pending bundle once shots stop arriving.
  void _schedulePendingBundle() {
    _bundleTimer?.cancel();
    _bundleTimer = Timer(const Duration(milliseconds: 400), () {
      // Ignore errors here: the next shot or sync writes the bundle again.
      _writePending().ignore();
    });
  }

  /// Publishes every ended session to the transfer box for the PC.
  Future<void> _writePending() async {
    final db = _db, box = _box;
    if (db == null || box == null) return;
    final records = await db.endedRecords();
    final counts = await db.pendingCounts();
    pendingSessionCount = counts.sessions;
    pendingShotCount = counts.shots;
    await box.writePending(SessionBundle(
      hasOpenSession: _session != null,
      sessions: records,
    ));
    notifyListeners();
  }

  /// Reads the transfer box and acts on the PC's command, if any: end the
  /// open session, and delete the sessions the PC has stored. Called when
  /// the app comes to the foreground and every few seconds while it stays
  /// there.
  Future<void> syncWithPc() async {
    if (_syncing) return;
    _syncing = true;
    try {
      await _storageReady;
      final db = _db, box = _box;
      if (db == null || box == null) return;
      final command = await box.readCommand();
      if (command == null) return;
      if (command.endSession) await endSession();
      if (command.acknowledged.isNotEmpty) {
        await _writeUnsaved();
        await db.deleteEndedSessions(command.acknowledged);
      }
      await _writePending();
      // Last, so the PC sees the command disappear only once the pending
      // bundle reflects everything above.
      await box.clearCommand();
    } finally {
      _syncing = false;
    }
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
    _bundleTimer?.cancel();
    _db?.close();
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
