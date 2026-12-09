import 'shot.dart';

/// Where a session's numbers came from: the built-in simulator, or a real
/// LM1 once the BLE driver exists.
class SessionSource {
  static const mock = 'mock';
  static const lm1 = 'lm1';

  static bool isValid(String s) => s == mock || s == lm1;

  /// Human label for the dashboards.
  static String label(String s) => s == lm1 ? 'LM1' : 'Mock';
}

/// A practice session: every shot from the first ball until the session is
/// ended, in the app or by the upload script. Shots are stored against it.
class PracticeSession {
  const PracticeSession({
    required this.id,
    required this.startedAt,
    this.endedAt,
    this.source = SessionSource.mock,
  });

  /// A shot this long after the previous one starts a new session, so a
  /// session never silently spans two visits to the range.
  static const maxIdle = Duration(hours: 4);

  final String id;

  /// Time of the first shot (UTC).
  final DateTime startedAt;

  /// Null while the session is open.
  final DateTime? endedAt;

  final String source;

  bool get isOpen => endedAt == null;

  PracticeSession copyWith({DateTime? endedAt}) => PracticeSession(
    id: id,
    startedAt: startedAt,
    endedAt: endedAt ?? this.endedAt,
    source: source,
  );

  static String newId() =>
      'session_${DateTime.now().toUtc().millisecondsSinceEpoch}';

  /// ---- JSON (bundles and the database) ----

  Map<String, dynamic> toJson() => {
    'id': id,
    'source': source,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'endedAt': endedAt?.toUtc().toIso8601String(),
  };

  /// Parses a session header; throws [FormatException] on bad input.
  static PracticeSession fromJson(Object? json) {
    final map = _map(json, 'session');
    final id = map['id'];
    final startedAt = _date(map['startedAt'], 'startedAt');
    final endedAt = map['endedAt'] == null
        ? null
        : _date(map['endedAt'], 'endedAt');
    final source = map['source'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Session has no id');
    }
    if (source is! String || !SessionSource.isValid(source)) {
      throw FormatException('Unknown session source: $source');
    }
    return PracticeSession(
      id: id,
      startedAt: startedAt,
      endedAt: endedAt,
      source: source,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PracticeSession &&
      other.id == id &&
      other.startedAt == startedAt &&
      other.endedAt == endedAt &&
      other.source == source;

  @override
  int get hashCode => Object.hash(id, startedAt, endedAt, source);
}

/// A session with its shots, oldest first. This is what travels in a
/// bundle and what the session store reads back.
class SessionRecord {
  const SessionRecord({required this.session, required this.shots});

  final PracticeSession session;
  final List<Shot> shots;

  Map<String, dynamic> toJson() => {
    ...session.toJson(),
    'shots': [for (final s in shots) _shotToJson(s)],
  };

  /// Parses a session with its shots; throws [FormatException] on bad
  /// input, so a damaged bundle is rejected whole instead of half-read.
  static SessionRecord fromJson(Object? json) {
    final map = _map(json, 'session');
    final session = PracticeSession.fromJson(map);
    final rawShots = map['shots'];
    if (rawShots is! List) {
      throw FormatException('Session ${session.id} has no shots list');
    }
    final shots = <Shot>[];
    for (final raw in rawShots) {
      shots.add(_shotFromJson(raw, session));
    }
    return SessionRecord(session: session, shots: shots);
  }
}

Map<String, dynamic> _map(Object? json, String what) {
  if (json is Map<String, dynamic>) return json;
  throw FormatException('$what is not an object');
}

DateTime _date(Object? value, String field) {
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed.toUtc();
  }
  throw FormatException('$field is not a date: $value');
}

double? _num(Object? v, String field) {
  if (v == null) return null;
  if (v is num && v.isFinite) return v.toDouble();
  throw FormatException('$field is not a number: $v');
}

/// A number the LM1 measures: every shot must have it.
double _required(Object? v, String field, String shotId) {
  final n = _num(v, field);
  if (n == null) throw FormatException('Shot $shotId has no $field');
  return n;
}

Map<String, dynamic> _shotToJson(Shot s) => {
  'id': s.id,
  'at': s.timestamp.toUtc().toIso8601String(),
  'clubId': s.clubId,
  'club': s.clubLabel,
  'ballMph': s.ballSpeedMph,
  'clubMph': s.clubSpeedMph,
  'carryYd': s.carryYards,
  'totalYd': s.totalYards,
  'launch': s.modeledLaunchAngleDeg,
  'apexFt': s.modeledApexFeet,
  'spin': s.modeledSpinRpm,
  'offlineYd': s.modeledOfflineYards,
  'sideYd': s.modeledSideDeviationYards,
};

Shot _shotFromJson(Object? json, PracticeSession session) {
  final m = _map(json, 'Shot');
  final id = m['id'];
  final clubId = m['clubId'];
  final club = m['club'];
  if (id is! String || id.isEmpty) {
    throw FormatException('Shot in ${session.id} has no id');
  }
  if (clubId is! String || club is! String) {
    throw FormatException('Shot $id has no club');
  }
  return Shot(
    id: id,
    timestamp: _date(m['at'], 'at'),
    clubId: clubId,
    clubLabel: club,
    ballSpeedMph: _required(m['ballMph'], 'ballMph', id),
    clubSpeedMph: _required(m['clubMph'], 'clubMph', id),
    carryYards: _required(m['carryYd'], 'carryYd', id),
    totalYards: _required(m['totalYd'], 'totalYd', id),
    modeledLaunchAngleDeg: _num(m['launch'], 'launch'),
    modeledApexFeet: _num(m['apexFt'], 'apexFt'),
    modeledSpinRpm: _num(m['spin'], 'spin'),
    modeledOfflineYards: _num(m['offlineYd'], 'offlineYd'),
    modeledSideDeviationYards: _num(m['sideYd'], 'sideYd'),
    isMock: session.source == SessionSource.mock,
  );
}

/// What the phone hands to the PC: every ended session still on it.
///
/// Plain JSON on purpose: small, diffable, and readable by the Python
/// upload tool without any shared code. Distances are yards, speeds mph,
/// angles degrees, apex feet and spin rpm, whatever the display unit.
class SessionBundle {
  const SessionBundle({
    required this.hasOpenSession,
    required this.sessions,
    this.exportedAt,
  });

  static const format = 'opengolf-sessions';

  /// Bump when the shape of a bundle changes in a way an older reader
  /// cannot understand. Readers reject other major versions.
  static const version = 1;

  static const appVersion = '0.1.0';

  /// True when the phone has a session in progress. It is not in [sessions]:
  /// a session only leaves the phone once it has ended.
  final bool hasOpenSession;

  /// Ended sessions, oldest first, each with its shots oldest first.
  final List<SessionRecord> sessions;

  final DateTime? exportedAt;

  int get shotCount => sessions.fold(0, (n, s) => n + s.shots.length);

  Map<String, dynamic> toJson() => {
    'format': format,
    'version': version,
    'app': appVersion,
    'exportedAt': (exportedAt ?? DateTime.now().toUtc()).toIso8601String(),
    'hasOpenSession': hasOpenSession,
    'sessions': [for (final s in sessions) s.toJson()],
  };

  /// Parses and validates a bundle. Throws [FormatException] with a plain
  /// reason when anything is wrong.
  static SessionBundle fromJson(Object? json) {
    final map = _map(json, 'Bundle');
    if (map['format'] != format) {
      throw const FormatException('Not an OpenGolf sessions file');
    }
    final version = map['version'];
    if (version is! int || version > SessionBundle.version) {
      throw FormatException(
        'Unsupported bundle version: $version '
        '(this reader understands up to ${SessionBundle.version})',
      );
    }
    final rawSessions = map['sessions'];
    if (rawSessions is! List) {
      throw const FormatException('Bundle has no sessions list');
    }
    final sessions = [for (final s in rawSessions) SessionRecord.fromJson(s)];
    final ids = sessions.map((s) => s.session.id).toSet();
    if (ids.length != sessions.length) {
      throw const FormatException('Bundle repeats a session');
    }
    for (final record in sessions) {
      if (record.session.isOpen) {
        throw FormatException('Session ${record.session.id} is still open');
      }
    }
    return SessionBundle(
      hasOpenSession: map['hasOpenSession'] == true,
      sessions: sessions,
      exportedAt: map['exportedAt'] is String
          ? DateTime.tryParse(map['exportedAt'] as String)?.toUtc()
          : null,
    );
  }
}

/// A request from the upload script, left in the transfer box for the app.
class PcCommand {
  const PcCommand({this.endSession = false, this.acknowledged = const []});

  /// Ask the app to end the session in progress so it can be uploaded.
  final bool endSession;

  /// Sessions the PC has stored safely; the app may delete them.
  final List<String> acknowledged;

  static const fileName = 'from-pc.json';

  Map<String, dynamic> toJson() => {
    'endSession': endSession,
    'ack': acknowledged,
  };

  /// Parses a command, or returns null when the file is not a command
  /// (an empty or damaged file is ignored rather than acted on).
  static PcCommand? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final ack = json['ack'];
    return PcCommand(
      endSession: json['endSession'] == true,
      acknowledged: ack is List
          ? [
              for (final id in ack)
                if (id is String) id,
            ]
          : [],
    );
  }
}
