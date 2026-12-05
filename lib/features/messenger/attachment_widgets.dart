import 'package:garbigo_frontend/core/files/download_url.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/messenger/messenger_common.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a file in the browser or the phone's own app for it. That is also how it is downloaded.
Future<void> openFileOutside(String? url) async {
  if (url == null || url.isEmpty) {
    Toaster.error('This file is not available.');
    return;
  }
  try {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok) Toaster.error('Could not open the file.');
  } catch (_) {
    Toaster.error('Could not open the file.');
  }
}

bool _isImage(ChatMessageModel m) => m.type == 'IMAGE' || (m.mimeType ?? '').startsWith('image/');

/// A file inside a bubble: a photo you can enlarge, or a card with the name, size and a way to open it.
class MessageFileView extends StatelessWidget {
  const MessageFileView({super.key, required this.message, required this.mine, required this.gallery});

  final ChatMessageModel message;
  final bool mine;

  /// Every photo in the conversation, so the viewer can step between them.
  final List<ChatMessageModel> gallery;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = message;
    final name = (m.fileName ?? '').isNotEmpty ? m.fileName! : 'File';
    final ink = mine ? p.onPrimary : p.textStrong;
    final soft = (mine ? p.onPrimary : p.textMuted).withValues(alpha: 0.85);
    if (_isImage(m) && (m.mediaUrl ?? '').isNotEmpty) {
      return GestureDetector(
        onTap: () => showImageViewer(context, gallery.isEmpty ? [m] : gallery, m),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(p.radius * 0.7),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280, maxHeight: 320, minWidth: 160, minHeight: 100),
            child: Image.network(
              m.mediaUrl!,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : SizedBox(height: 160, width: 220, child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: p.primary))),
              errorBuilder: (_, __, ___) => SizedBox(
                height: 120,
                width: 220,
                child: Center(child: Icon(Icons.broken_image_outlined, color: soft, size: 36)),
              ),
            ),
          ),
        ),
      );
    }
    final video = m.type == 'VIDEO';
    final voice = m.type == 'VOICE';
    return InkWell(
      onTap: () => openFileOutside(m.mediaUrl),
      borderRadius: BorderRadius.circular(p.radius * 0.7),
      child: Container(
        width: 250,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: (mine ? p.onPrimary : p.primary).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(p.radius * 0.7),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: (mine ? p.onPrimary : p.primary).withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
              child: Icon(
                video ? Icons.play_circle_outline : (voice ? Icons.graphic_eq : iconForFile(name, mime: m.mimeType)),
                color: mine ? p.onPrimary : p.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (sizeLabel(m.fileSize).isNotEmpty) sizeLabel(m.fileSize),
                      video ? 'Tap to play' : (voice ? 'Tap to listen' : 'Tap to open'),
                    ].join(' · '),
                    style: TextStyle(color: soft, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Save',
              onPressed: () => downloadUrlAs(m.mediaUrl, name, sizeBytes: m.fileSize),
              icon: Icon(Icons.download_outlined, size: 20, color: soft),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            ),
          ],
        ),
      ),
    );
  }
}

/// Every photo of the conversation in a window, with arrows to step through them, pinch or scroll to zoom, and a button
/// to open the original.
Future<void> showImageViewer(BuildContext context, List<ChatMessageModel> images, ChatMessageModel start) {
  final list = images.where((m) => (m.mediaUrl ?? '').isNotEmpty && _isImage(m)).toList();
  final first = list.indexWhere((m) => m.id == start.id);
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (_) => _ImageViewer(images: list, index: first < 0 ? 0 : first),
  );
}

class _ImageViewer extends StatefulWidget {
  const _ImageViewer({required this.images, required this.index});

  final List<ChatMessageModel> images;
  final int index;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late int _i = widget.index;

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) return const SizedBox.shrink();
    final m = widget.images[_i];
    final p = context.palette;
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: SizedBox.expand(
        child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 5,
                child: Center(
                  child: Image.network(
                    m.mediaUrl!,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, progress) =>
                        progress == null ? child : Center(child: CircularProgressIndicator(color: p.primary)),
                    errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 64),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black54, Colors.transparent]),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.senderName.isEmpty ? 'Photo' : m.senderName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        Text('${dayHeading(m.createdAt)}, ${hm(m.createdAt)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Save',
                    onPressed: () => downloadUrlAs(
                      m.mediaUrl,
                      (m.fileName ?? '').isNotEmpty ? m.fileName! : 'photo.jpg',
                      sizeBytes: m.fileSize,
                    ),
                    icon: const Icon(Icons.download_outlined, color: Colors.white),
                  ),
                  IconButton(tooltip: 'Open original', onPressed: () => openFileOutside(m.mediaUrl), icon: const Icon(Icons.open_in_new, color: Colors.white)),
                  IconButton(tooltip: 'Close', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close, color: Colors.white)),
                ],
              ),
            ),
          ),
          if (_i > 0)
            Positioned(
              left: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: IconButton.filledTonal(onPressed: () => setState(() => _i--), icon: const Icon(Icons.chevron_left)),
              ),
            ),
          if (_i < widget.images.length - 1)
            Positioned(
              right: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: IconButton.filledTonal(onPressed: () => setState(() => _i++), icon: const Icon(Icons.chevron_right)),
              ),
            ),
          if ((m.content).isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(16),
                color: Colors.black54,
                child: Text(m.content, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
              ),
            ),
        ],
        ),
      ),
    );
  }
}
