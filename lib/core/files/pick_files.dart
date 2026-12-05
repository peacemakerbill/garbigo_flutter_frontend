import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/foundation.dart';

/// Opens the system dialog to choose files, on every platform, with nothing for the person to install.
///
/// file_picker opens the dialog through helper programs on Linux (zenity, qarma or kdialog), and fails on a computer
/// that has none of them. On Linux this therefore uses file_selector, which opens the same GTK dialog the app window is
/// already built on. Windows, macOS, phones and browsers use file_picker, which has its own dialog there.
///
/// Takes and returns what file_picker does, so a call reads like `FilePicker.platform.pickFiles`. Returns null when the
/// person cancels.
Future<FilePickerResult?> pickFilesAnywhere({
  FileType type = FileType.any,
  List<String>? allowedExtensions,
  bool allowMultiple = false,
  bool withData = false,
}) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.linux) {
    try {
      final picked = await fs.openFiles(acceptedTypeGroups: _groupsFor(type, allowedExtensions));
      if (picked.isEmpty) return null;
      final chosen = allowMultiple ? picked : <fs.XFile>[picked.first];
      final files = <PlatformFile>[];
      for (final file in chosen) {
        files.add(PlatformFile(
          name: file.name,
          size: await file.length(),
          path: file.path,
          bytes: withData ? await file.readAsBytes() : null,
        ));
      }
      return FilePickerResult(files);
    } catch (e) {
      debugPrint('The GTK file dialog could not open, trying file_picker: $e');
    }
  }
  return FilePicker.platform.pickFiles(
    type: type,
    allowedExtensions: allowedExtensions,
    allowMultiple: allowMultiple,
    withData: withData,
  );
}

const List<String> _imageExt = <String>['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic', 'heif'];
const List<String> _videoExt = <String>['mp4', 'mov', 'mkv', 'webm', 'avi', 'm4v', '3gp'];
const List<String> _audioExt = <String>['mp3', 'm4a', 'aac', 'wav', 'ogg', 'opus', 'flac'];

/// Linux matches file names letter for letter, so each extension is offered in lower and upper case.
List<String> _both(List<String> extensions) => <String>[...extensions, ...extensions.map((e) => e.toUpperCase())];

List<fs.XTypeGroup> _groupsFor(FileType type, List<String>? allowed) {
  switch (type) {
    case FileType.image:
      return <fs.XTypeGroup>[fs.XTypeGroup(label: 'Pictures', extensions: _both(_imageExt), mimeTypes: const ['image/*'])];
    case FileType.video:
      return <fs.XTypeGroup>[fs.XTypeGroup(label: 'Videos', extensions: _both(_videoExt), mimeTypes: const ['video/*'])];
    case FileType.audio:
      return <fs.XTypeGroup>[fs.XTypeGroup(label: 'Audio', extensions: _both(_audioExt), mimeTypes: const ['audio/*'])];
    case FileType.media:
      return <fs.XTypeGroup>[
        fs.XTypeGroup(
          label: 'Pictures and videos',
          extensions: _both(<String>[..._imageExt, ..._videoExt]),
          mimeTypes: const ['image/*', 'video/*'],
        ),
      ];
    case FileType.custom:
      final list = (allowed ?? const <String>[]).map((e) => e.replaceFirst('.', '')).where((e) => e.isNotEmpty).toList();
      if (list.isEmpty) return const <fs.XTypeGroup>[];
      return <fs.XTypeGroup>[fs.XTypeGroup(label: 'Files', extensions: _both(list))];
    case FileType.any:
      return const <fs.XTypeGroup>[];
  }
}
