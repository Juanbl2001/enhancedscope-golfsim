import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/session_bundle.dart';
import 'transfer_box.dart';

/// File-based [TransferBox] living in [directory].
class FileTransferBox implements TransferBox {
  FileTransferBox(this.directory);

  final Directory directory;

  File get _pending =>
      File(p.join(directory.path, TransferBox.pendingFileName));
  File get _command => File(p.join(directory.path, PcCommand.fileName));

  /// Writes the pending bundle atomically (temporary file, then rename),
  /// so a pull never sees a half-written file.
  @override
  Future<void> writePending(SessionBundle bundle) async {
    await directory.create(recursive: true);
    final tmp = File('${_pending.path}.tmp');
    await tmp.writeAsString(jsonEncode(bundle.toJson()), flush: true);
    await tmp.rename(_pending.path);
  }

  /// Writes the command file. The PC side pushes it with adb instead.
  @override
  Future<void> putCommand(PcCommand command) async {
    await directory.create(recursive: true);
    await _command.writeAsString(jsonEncode(command.toJson()), flush: true);
  }

  /// Reads the PC's command, or returns null when there is none. A
  /// damaged file is removed at once: the app never acts on a command it
  /// could not read.
  @override
  Future<PcCommand?> readCommand() async {
    if (!await _command.exists()) return null;
    try {
      final command = PcCommand.fromJson(
        jsonDecode(await _command.readAsString()),
      );
      if (command != null) return command;
    } on FormatException {
      // Unreadable commands are discarded below.
    }
    await _command.delete();
    return null;
  }

  @override
  Future<void> clearCommand() async {
    if (await _command.exists()) await _command.delete();
  }

  /// Reads the pending bundle back (used by tests).
  @override
  Future<SessionBundle?> readPending() async {
    if (!await _pending.exists()) return null;
    return SessionBundle.fromJson(jsonDecode(await _pending.readAsString()));
  }
}
