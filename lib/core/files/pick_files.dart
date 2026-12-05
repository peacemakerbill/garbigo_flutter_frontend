import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/foundation.dart';

/// A file the person chose. The contents are already read into memory, so it can be sent or previewed straight away.
class PickedFile {
  const PickedFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  int get size => bytes.length;
}

/// Opens the system dialog to choose files, on every platform, with nothing for the person to install.
///
/// On Linux this uses file_selector, which opens the same GTK dialog the app window is already built on, so it works on
/// any desktop without a helper program or a desktop portal. Windows, macOS, phones and browsers use file_picker, which
/// has its own dialog there.
///
/// Returns an empty list when the person cancels. Every file comes back with its contents read.
Future<List<PickedFile>> pickFilesAnywhere({
  FileType type = FileType.any,
  List<String>? allowedExtensions,
  bool allowMultiple = false,
}) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.linux) {
    try {
      final groups = _groupsFor(type, allowedExtensions);
      final List<fs.XFile> chosen;
      if (allowMultiple) {
        chosen = await fs.openFiles(acceptedTypeGroups: groups);
      } else {
        final one = await fs.openFile(acceptedTypeGroups: groups);
        chosen = one == null ? const <fs.XFile>[] : <fs.XFile>[one];
      }
      return <PickedFile>[
        for (final file in chosen) PickedFile(name: file.name, bytes: await file.readAsBytes()),
      ];
    } catch (e) {
      debugPrint('The GTK file dialog could not open, trying file_picker: $e');
    }
  }
  final List<PlatformFile> chosen;
  if (allowMultiple) {
    chosen = await FilePicker.pickFiles(type: type, allowedExtensions: allowedExtensions);
  } else {
    final one = await FilePicker.pickFile(type: type, allowedExtensions: allowedExtensions);
    chosen = one == null ? const <PlatformFile>[] : <PlatformFile>[one];
  }
  return <PickedFile>[
    for (final file in chosen) PickedFile(name: file.name, bytes: await file.readAsBytes()),
  ];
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
