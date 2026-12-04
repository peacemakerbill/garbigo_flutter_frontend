import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// Asks where to save a file and writes it there. Phones write the bytes themselves, computers return a path and the
/// bytes are written here. Returns false when the person cancels.
Future<bool> saveBytesAs(String fileName, Uint8List bytes) async {
  final mobile = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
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
}
