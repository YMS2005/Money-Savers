import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import 'local_store.dart';

/// Outcome of a backup operation, so the UI can show the right message.
enum BackupResult { success, cancelled, invalid }

/// JSON backup of everything the app stores.
///
/// Export hands the file to the system share sheet (Drive, Files, mail…), so
/// the user decides where a copy of their data lives. Import reads a file
/// through the system picker.
class BackupService {
  static Future<BackupResult> export() async {
    final data = await LocalStore.buildBackup();
    final json = const JsonEncoder.withIndent('  ').convert(data);
    final bytes = Uint8List.fromList(utf8.encode(json));
    final now = DateTime.now();
    final stamp =
        '${now.year}${_two(now.month)}${_two(now.day)}-${_two(now.hour)}${_two(now.minute)}';
    final name = 'money-savers-backup-$stamp.json';

    try {
      await Share.shareXFiles(
        [XFile.fromData(bytes, mimeType: 'application/json', name: name)],
        subject: 'Money Savers backup',
        fileNameOverrides: [name],
      );
      return BackupResult.success;
    } catch (_) {
      return BackupResult.cancelled;
    }
  }

  static Future<BackupResult> import() async {
    FilePickerResult? picked;
    try {
      picked = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
    } catch (_) {
      return BackupResult.invalid;
    }

    if (picked == null || picked.files.isEmpty) return BackupResult.cancelled;

    final bytes = picked.files.first.bytes;
    if (bytes == null) return BackupResult.invalid;

    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map) return BackupResult.invalid;
      final restored = await LocalStore.importBackup(
        Map<String, dynamic>.from(decoded),
      );
      return restored ? BackupResult.success : BackupResult.invalid;
    } catch (_) {
      return BackupResult.invalid;
    }
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}
