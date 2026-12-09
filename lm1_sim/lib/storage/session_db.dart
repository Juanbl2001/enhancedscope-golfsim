import 'package:sqflite/sqflite.dart';

import '../models/session_bundle.dart';
import '../models/shot.dart';

/// The phone's session store (SQLite).
///
/// One row per session and one per shot. The app writes shots here as they
/// arrive, so nothing depends on the app staying open. Only the session
/// database depends on this class: the PC keeps its own copy, fed by
/// bundles built from [endedRecords].
///
/// Takes a [DatabaseFactory] rather than calling sqflite directly, so the
/// tests run this exact schema on the desktop.
class SessionDb {
  SessionDb._(this._db);

  final Database _db;

  static const fileName = 'sessions.db';

  /// Schema version 1. Future changes go through `onUpgrade` with a new
  /// version, never by editing this in place.
  static const _schema = '''
CREATE TABLE sessions (
  id TEXT PRIMARY KEY,
  source TEXT NOT NULL,
  started_at INTEGER NOT NULL,
  ended_at INTEGER
);
CREATE TABLE shots (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
  ts INTEGER NOT NULL,
  club_id TEXT NOT NULL,
  club_label TEXT NOT NULL,
  ball_mph REAL NOT NULL,
  club_mph REAL NOT NULL,
  carry_yd REAL NOT NULL,
  total_yd REAL NOT NULL,
  launch REAL,
  apex_ft REAL,
  spin REAL,
  offline_yd REAL,
  side_yd REAL
);
CREATE INDEX shots_by_session ON shots(session_id, ts);
''';

  static Future<SessionDb> open(DatabaseFactory factory, String path) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute(_schema),
      ),
    );
    return SessionDb._(db);
  }

  Future<void> close() => _db.close();

  /// Stores a shot, creating its session row if needed. Safe to repeat:
  /// a shot or session already present is left alone.
  Future<void> insertShot(PracticeSession session, Shot shot) {
    return _db.transaction((tx) async {
      await tx.insert('sessions', {
        'id': session.id,
        'source': session.source,
        'started_at': session.startedAt.millisecondsSinceEpoch,
        'ended_at': session.endedAt?.millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await tx.insert(
        'shots',
        _shotRow(session.id, shot),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    });
  }

  /// Closes a session if it is open. A time in the past is kept as is.
  Future<void> endSession(String id, DateTime at) async {
    await _db.rawUpdate(
      'UPDATE sessions SET ended_at = ? '
      'WHERE id = ? AND ended_at IS NULL',
      [at.toUtc().millisecondsSinceEpoch, id],
    );
  }

  /// The session still in progress with its shots (oldest first), or
  /// null.
  Future<SessionRecord?> openRecord() async {
    final rows = await _db.query(
      'sessions',
      where: 'ended_at IS NULL',
      orderBy: 'started_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final session = _sessionFromRow(rows.first);
    return SessionRecord(session: session, shots: await _shotsOf(session.id));
  }

  /// Ended sessions, oldest first, each with its shots oldest first.
  Future<List<SessionRecord>> endedRecords() async {
    final rows = await _db.query(
      'sessions',
      where: 'ended_at IS NOT NULL',
      orderBy: 'started_at ASC',
    );
    final records = <SessionRecord>[];
    for (final row in rows) {
      final session = _sessionFromRow(row);
      records.add(
        SessionRecord(session: session, shots: await _shotsOf(session.id)),
      );
    }
    return records;
  }

  /// Number of ended sessions and their shots: what waits for upload.
  Future<({int sessions, int shots})> pendingCounts() async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n, '
      '(SELECT COUNT(*) FROM shots WHERE session_id IN '
      ' (SELECT id FROM sessions WHERE ended_at IS NOT NULL)) AS shots '
      'FROM sessions WHERE ended_at IS NOT NULL',
    );
    final first = rows.first;
    return (sessions: first['n'] as int, shots: first['shots'] as int);
  }

  /// Deletes ended sessions by id. A session that is still open is never
  /// deleted, whatever the caller asks for, so an upload can never take
  /// shots that have not been handed over.
  Future<void> deleteEndedSessions(Iterable<String> ids) async {
    final list = ids.toSet().toList();
    if (list.isEmpty) return;
    final marks = List.filled(list.length, '?').join(',');
    await _db.transaction((tx) async {
      const ended =
          'session_id IN (SELECT id FROM sessions '
          'WHERE ended_at IS NOT NULL)';
      await tx.rawDelete(
        'DELETE FROM shots WHERE $ended AND session_id IN ($marks)',
        list,
      );
      await tx.rawDelete(
        'DELETE FROM sessions WHERE ended_at IS NOT NULL AND id IN ($marks)',
        list,
      );
    });
  }

  /// Shots of one session, as stored (oldest first).
  Future<List<Shot>> _shotsOf(String sessionId) async {
    final rows = await _db.query(
      'shots',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'ts ASC',
    );
    return [for (final row in rows) _shotFromRow(row)];
  }

  static Map<String, Object?> _shotRow(String sessionId, Shot s) => {
    'id': s.id,
    'session_id': sessionId,
    'ts': s.timestamp.millisecondsSinceEpoch,
    'club_id': s.clubId,
    'club_label': s.clubLabel,
    'ball_mph': s.ballSpeedMph,
    'club_mph': s.clubSpeedMph,
    'carry_yd': s.carryYards,
    'total_yd': s.totalYards,
    'launch': s.modeledLaunchAngleDeg,
    'apex_ft': s.modeledApexFeet,
    'spin': s.modeledSpinRpm,
    'offline_yd': s.modeledOfflineYards,
    'side_yd': s.modeledSideDeviationYards,
  };

  static PracticeSession _sessionFromRow(Map<String, Object?> row) {
    final endedAt = row['ended_at'] as int?;
    return PracticeSession(
      id: row['id'] as String,
      source: row['source'] as String,
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        row['started_at'] as int,
        isUtc: true,
      ),
      endedAt: endedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(endedAt, isUtc: true),
    );
  }

  static Shot _shotFromRow(Map<String, Object?> row) {
    double? opt(String key) => row[key] as double?;
    double req(String key) => (row[key] as num).toDouble();

    return Shot(
      id: row['id'] as String,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        row['ts'] as int,
        isUtc: true,
      ),
      clubId: row['club_id'] as String,
      clubLabel: row['club_label'] as String,
      ballSpeedMph: req('ball_mph'),
      clubSpeedMph: req('club_mph'),
      carryYards: req('carry_yd'),
      totalYards: req('total_yd'),
      modeledLaunchAngleDeg: opt('launch'),
      modeledApexFeet: opt('apex_ft'),
      modeledSpinRpm: opt('spin'),
      modeledOfflineYards: opt('offline_yd'),
      modeledSideDeviationYards: opt('side_yd'),
    );
  }
}
