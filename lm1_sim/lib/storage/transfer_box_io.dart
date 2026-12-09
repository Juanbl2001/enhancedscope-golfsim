import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'file_transfer_box.dart';
import 'transfer_box.dart';

/// Opens the transfer box in the app's external files directory: the one
/// place adb can read and write without rooting the phone. Returns null
/// when the device has no external storage.
Future<TransferBox?> openTransferBox() async {
  final ext = await getExternalStorageDirectory();
  if (ext == null) return null;
  return FileTransferBox(
    Directory(p.join(ext.path, TransferBox.transferDirName)),
  );
}

/// The app's private folder for its database (not reachable over USB).
Future<String?> appSupportPath() async =>
    (await getApplicationSupportDirectory()).path;
