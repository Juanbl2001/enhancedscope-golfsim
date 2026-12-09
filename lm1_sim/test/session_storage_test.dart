import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lm1_sim/models/session_bundle.dart';
import 'package:lm1_sim/models/shot.dart';
import 'package:lm1_sim/storage/file_transfer_box.dart';
import 'package:lm1_sim/storage/session_db.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Shot _shot(int n, {String clubId = 'driver'}) => Shot(
  id: 'shot_$n',
  timestamp: DateTime.utc(2026, 12, 9, 10, 0, n),
  clubId: clubId,
  clubLabel: 'Driver',
  ballSpeedMph: 140,
  clubSpeedMph: 98,
  carryYards: 200 + n.toDouble(),
  totalYards: 220 + n.toDouble(),
  modeledApexFeet: 80,
  isMock: true,
);

void main() {
  late Directory tmp;
  late SessionDb db;

  setUp(() async {
    sqfliteFfiInit();
    tmp = await Directory.systemTemp.createTemp('opengolf_test');
    db = await SessionDb.open(
      databaseFactoryFfi,
      p.join(tmp.path, 'sessions.db'),
    );
  });

  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  group('SessionDb', () {
    test('gives back the shots that were saved', () async {
      final session = PracticeSession(
        id: 's1',
        startedAt: DateTime.utc(2026, 12, 9, 10),
      );
      await db.insertShot(session, _shot(1));
      await db.insertShot(session, _shot(2));

      final record = (await db.openRecord())!;
      expect(record.session, session);
      // A record's shots are oldest first, like everywhere else.
      expect(record.shots.map((s) => s.id), ['shot_1', 'shot_2']);
      // What the LM1 measured and what the app modeled both survive.
      expect(record.shots.first.carryYards, 201);
      expect(record.shots.first.modeledApexFeet, 80);
      expect(record.shots.first.modeledLaunchAngleDeg, isNull);
    });

    test('saving the same shot twice stores it once', () async {
      final session = PracticeSession(
        id: 's1',
        startedAt: DateTime.utc(2026, 12, 9, 10),
      );
      await db.insertShot(session, _shot(1));
      await db.insertShot(session, _shot(1));
      expect((await db.openRecord())!.shots, hasLength(1));
    });

    test('an ended session waits for upload; an open one does not', () async {
      final open = PracticeSession(
        id: 'open',
        startedAt: DateTime.utc(2026, 12, 9, 10),
      );
      final done = PracticeSession(
        id: 'done',
        startedAt: DateTime.utc(2026, 12, 9, 12),
      );
      await db.insertShot(open, _shot(1));
      await db.insertShot(done, _shot(2));
      await db.insertShot(done, _shot(3));
      await db.endSession('done', DateTime.utc(2026, 12, 9, 13));

      final pending = await db.endedRecords();
      expect(pending.map((r) => r.session.id), ['done']);
      expect(pending.single.shots.map((s) => s.id), ['shot_2', 'shot_3']);
      expect(await db.pendingCounts(), (sessions: 1, shots: 2));
      expect(await db.openRecord(), isNotNull);
    });

    test('never deletes a session that is still open', () async {
      final open = PracticeSession(
        id: 'open',
        startedAt: DateTime.utc(2026, 12, 9, 10),
      );
      final done = PracticeSession(
        id: 'done',
        startedAt: DateTime.utc(2026, 12, 9, 12),
      );
      await db.insertShot(open, _shot(1));
      await db.insertShot(done, _shot(2));
      await db.endSession('done', DateTime.utc(2026, 12, 9, 13));

      await db.deleteEndedSessions(['done', 'open', 'unknown']);

      expect(await db.openRecord(), isNotNull);
      expect(await db.endedRecords(), isEmpty);
      expect(await db.pendingCounts(), (sessions: 0, shots: 0));
    });
  });

  group('SessionBundle', () {
    final session = PracticeSession(
      id: 's1',
      startedAt: DateTime.utc(2026, 12, 9, 10),
      endedAt: DateTime.utc(2026, 12, 9, 11),
      source: SessionSource.mock,
    );

    test('survives a JSON round trip', () {
      final bundle = SessionBundle(
        hasOpenSession: true,
        sessions: [
          SessionRecord(session: session, shots: [_shot(1), _shot(2)]),
        ],
      );
      final text = jsonEncode(bundle.toJson());

      final back = SessionBundle.fromJson(jsonDecode(text));
      expect(back.hasOpenSession, isTrue);
      expect(back.shotCount, 2);
      expect(back.sessions.single.session, session);
      expect(back.sessions.single.shots.map((s) => s.carryYards), [201, 202]);
      expect(back.sessions.single.shots.first.isMock, isTrue);
    });

    test('rejects a file that is not a bundle', () {
      expect(
        () => SessionBundle.fromJson({'format': 'something-else'}),
        throwsFormatException,
      );
      expect(() => SessionBundle.fromJson('nope'), throwsFormatException);
    });

    test('rejects a version from the future', () {
      final json = const SessionBundle(
        hasOpenSession: false,
        sessions: [],
      ).toJson()..['version'] = SessionBundle.version + 1;
      expect(() => SessionBundle.fromJson(json), throwsFormatException);
    });

    test('rejects an open session: those have not finished', () {
      final json = {
        ...const SessionBundle(hasOpenSession: false, sessions: []).toJson(),
        'sessions': [
          SessionRecord(
            session: PracticeSession(
              id: 's1',
              startedAt: DateTime.utc(2026, 12, 9),
            ),
            shots: [_shot(1)],
          ).toJson(),
        ],
      };
      expect(() => SessionBundle.fromJson(json), throwsFormatException);
    });

    test('rejects a session with a missing measurement', () {
      final json = {
        ...const SessionBundle(hasOpenSession: false, sessions: []).toJson(),
        'sessions': [
          {
            ...session.toJson(),
            'shots': [
              {'id': 'x', 'clubId': 'driver'},
            ],
          },
        ],
      };
      expect(() => SessionBundle.fromJson(json), throwsFormatException);
    });
  });

  group('TransferBox', () {
    test('hands the pending bundle and a command to the PC and back', () async {
      final box = FileTransferBox(tmp);
      final bundle = SessionBundle(
        hasOpenSession: false,
        sessions: [
          SessionRecord(
            session: PracticeSession(
              id: 's1',
              startedAt: DateTime.utc(2026),
              endedAt: DateTime.utc(2026, 1, 2),
            ),
            shots: [_shot(1)],
          ),
        ],
      );

      await box.writePending(bundle);
      expect((await box.readPending())!.shotCount, 1);

      expect(await box.readCommand(), isNull);
      await box.putCommand(
        const PcCommand(endSession: true, acknowledged: ['s1']),
      );
      final command = (await box.readCommand())!;
      expect(command.endSession, isTrue);
      expect(command.acknowledged, ['s1']);
      // The command stays until the app reports that it is done.
      expect((await box.readCommand())!.acknowledged, ['s1']);
      await box.clearCommand();
      expect(await box.readCommand(), isNull);
    });

    test('ignores a damaged command instead of acting on it', () async {
      final box = FileTransferBox(tmp);
      await box.putCommand(const PcCommand(acknowledged: ['s1']));
      await File(p.join(tmp.path, PcCommand.fileName)).writeAsString('{oops');
      expect(await box.readCommand(), isNull);
      expect(
        await File(p.join(tmp.path, PcCommand.fileName)).exists(),
        isFalse,
      );
    });
  });
}
