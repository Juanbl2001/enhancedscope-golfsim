import '../models/session_bundle.dart';

export '../models/session_bundle.dart' show PcCommand;

export 'transfer_box_stub.dart' if (dart.library.io) 'transfer_box_io.dart';

/// The transfer box: one folder that both the app and the PC can reach
/// over USB (the app's external files directory).
///
/// - `pending.opengolf` is written by the app: every ended session still
///   on the phone. The upload script pulls it.
/// - `from-pc.json` is written by the PC: a command for the app (end the
///   open session, delete sessions it has stored). The app removes the
///   file only after it has acted on the command, so "the file is gone"
///   tells the PC the work is done and the pending bundle is current.
///
/// There is no network, server or account in this path: nothing leaves
/// the phone except through a cable.
///
abstract class TransferBox {
  /// The file the upload script pulls.
  static const pendingFileName = 'pending.opengolf';

  static const transferDirName = 'transfer';

  Future<void> writePending(SessionBundle bundle);

  Future<PcCommand?> readCommand();

  Future<void> clearCommand();

  Future<void> putCommand(PcCommand command);

  Future<SessionBundle?> readPending();
}
