import 'package:file_picker/file_picker.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/messenger/messenger_common.dart';
import 'package:material_ui/material_ui.dart';

/// What the person chose in the preview: the files still ticked and the caption to send with them.
class SendChoice {
  const SendChoice(this.files, this.caption);
  final List<PlatformFile> files;
  final String caption;
}

/// Shows the files about to be sent, photos as pictures and the rest as cards, with a caption box. Returns null when the
/// person cancels.
Future<SendChoice?> showSendPreview(BuildContext context, List<PlatformFile> files, {String recipient = ''}) {
  return showDialog<SendChoice>(
    context: context,
    builder: (_) => _SendPreview(files: files, recipient: recipient),
  );
}

class _SendPreview extends StatefulWidget {
  const _SendPreview({required this.files, required this.recipient});

  final List<PlatformFile> files;
  final String recipient;

  @override
  State<_SendPreview> createState() => _SendPreviewState();
}

class _SendPreviewState extends State<_SendPreview> {
  late List<PlatformFile> _files = [...widget.files];
  final TextEditingController _caption = TextEditingController();

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  bool _isPhoto(PlatformFile f) => f.bytes != null && isImageName(f.name);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final single = _files.length == 1;
    return Dialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(p.radius + 4)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.recipient.isEmpty ? 'Send ${_files.length == 1 ? 'file' : '${_files.length} files'}' : 'Send to ${widget.recipient}',
                      style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontWeight: FontWeight.w700, fontSize: 18),
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close, color: p.textMuted)),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: single ? _big(p, _files.first) : _list(p),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: TextField(
                controller: _caption,
                maxLines: 3,
                minLines: 1,
                decoration: const InputDecoration(hintText: 'Add a caption (optional)', isDense: true),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _files.isEmpty ? null : () => Navigator.of(context).pop(SendChoice(_files, _caption.text.trim())),
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: Text(_files.length > 1 ? 'Send ${_files.length}' : 'Send'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _big(GarbigoPalette p, PlatformFile f) {
    if (_isPhoto(f)) {
      return Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(p.radius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: Image.memory(f.bytes!, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 8),
          Text('${f.name}  ·  ${sizeLabel(f.size)}', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
        ],
      );
    }
    return _tile(p, f, removable: false);
  }

  Widget _list(GarbigoPalette p) => Column(children: [for (final f in _files) _tile(p, f, removable: true)]);

  Widget _tile(GarbigoPalette p, PlatformFile f, {required bool removable}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: p.background, borderRadius: BorderRadius.circular(p.radius), border: Border.all(color: p.outline)),
      child: Row(
        children: [
          if (_isPhoto(f))
            ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 48, height: 48, child: Image.memory(f.bytes!, fit: BoxFit.cover)))
          else
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(8)),
              child: Icon(iconForFile(f.name), color: p.primary),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600)),
                Text(sizeLabel(f.size), style: TextStyle(color: p.textMuted, fontSize: 12)),
              ],
            ),
          ),
          if (removable) IconButton(tooltip: 'Remove', onPressed: () => setState(() => _files = [..._files]..remove(f)), icon: Icon(Icons.close, size: 18, color: p.textMuted)),
        ],
      ),
    );
  }
}
