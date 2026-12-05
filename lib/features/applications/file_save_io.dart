import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/foundation.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';

/// Asks where to save a file and writes it there. Returns false when the person cancels.
///
/// Nothing has to be installed for this to work:
///  - Phones: file_picker writes the bytes itself.
///  - Windows and macOS: file_picker opens the system dialog and the bytes are written here.
///  - Linux: file_selector opens the GTK dialog the app is already built on. file_picker would need zenity, qarma or
///    kdialog there, which a computer may not have.
///  - If a dialog still cannot open for any reason, the file is saved into the Downloads folder and the person is told
///    where it went, so a save never ends in an error.
Future<bool> saveBytesAs(String fileName, Uint8List bytes) async {
  final platform = defaultTargetPlatform;
  final mobile = platform == TargetPlatform.android || platform == TargetPlatform.iOS;
  try {
    if (platform == TargetPlatform.linux) {
      final location = await fs.getSaveLocation(suggestedName: fileName);
      if (location == null) return false;
      await File(location.path).writeAsBytes(bytes);
      return true;
    }
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save file',
      fileName: fileName,
      bytes: mobile ? bytes : null,
    );
    if (path == null) return false;
    if (!mobile) {
      await File(path).writeAsBytes(bytes);
    }
    return true;
  } catch (e) {
    if (mobile) rethrow;
    debugPrint('The save dialog could not open, saving to Downloads: $e');
    return _saveToDownloads(fileName, bytes);
  }
}

Future<bool> _saveToDownloads(String fileName, Uint8List bytes) async {
  final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
  if (home == null || home.isEmpty) {
    throw const FileSystemException('There is no folder to save the file into.');
  }
  final sep = Platform.pathSeparator;
  final dir = Directory('$home${sep}Downloads');
  await dir.create(recursive: true);
  final safe = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  final clean = safe.isEmpty ? 'download' : safe;
  final dot = clean.lastIndexOf('.');
  final stem = dot > 0 ? clean.substring(0, dot) : clean;
  final ext = dot > 0 ? clean.substring(dot) : '';
  var file = File('${dir.path}$sep$clean');
  var n = 2;
  while (await file.exists()) {
    file = File('${dir.path}$sep$stem ($n)$ext');
    n++;
  }
  await file.writeAsBytes(bytes);
  Toaster.info('The save dialog could not open, so the file was saved to ${file.path}');
  return true;
}
