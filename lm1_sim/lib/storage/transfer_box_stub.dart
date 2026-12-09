import 'transfer_box.dart';

/// Platforms without a file system (the browser) have no transfer box and
/// no database folder.
Future<TransferBox?> openTransferBox() async => null;

Future<String?> appSupportPath() async => null;
