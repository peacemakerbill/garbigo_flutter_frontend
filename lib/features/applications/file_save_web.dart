import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// In a browser the file is handed to the download manager.
Future<bool> saveBytesAs(String fileName, Uint8List bytes) async {
  await FilePicker.platform.saveFile(fileName: fileName, bytes: bytes);
  return true;
}
