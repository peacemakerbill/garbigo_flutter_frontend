import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/ai/data/ai_studio_repository.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_studio_provider.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_design_sheet.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_email_sheet.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_ui.dart';
import 'package:garbigo_frontend/features/applications/file_save.dart';
import 'package:material_ui/material_ui.dart';

/// A document the assistant made: a picture of the first page, what is in it, a download button for every file type,
/// and buttons to email it or change its design. The file itself is drawn by the service when a button is pressed.
class AiDocumentCard extends ConsumerStatefulWidget {
  const AiDocumentCard({super.key, required this.document, required this.onDescribe});

  final AiDocument document;

  /// Sends a sentence to the assistant, for the "describe the look" box.
  final void Function(String text) onDescribe;

  @override
  ConsumerState<AiDocumentCard> createState() => _AiDocumentCardState();
}

class _AiDocumentCardState extends ConsumerState<AiDocumentCard> {
  late AiDocument _doc = widget.document;
  Uint8List? _preview;
  bool _previewLoading = true;
  bool _previewMissing = false;
  String? _busy;
  bool _gone = false;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  AiStudioRepository get _repo => ref.read(aiStudioRepositoryProvider);

  Future<void> _loadPreview() async {
    final version = ++_version;
    if (mounted) setState(() => _previewLoading = true);
    try {
      final bytes = await _repo.preview(_doc.id);
      if (!mounted || version != _version) return;
      setState(() {
        _preview = bytes;
        _previewMissing = bytes == null;
        _previewLoading = false;
      });
    } catch (_) {
      if (!mounted || version != _version) return;
      setState(() {
        _previewMissing = true;
        _previewLoading = false;
      });
    }
  }

  Future<void> _download(String ext) async {
    if (_busy != null) return;
    setState(() => _busy = ext);
    try {
      final file = await _repo.download(_doc, ext);
      final saved = await saveBytesAs(file.fileName, file.bytes);
      if (saved) Toaster.success('Saved ${file.fileName}');
    } catch (e) {
      Toaster.error(aiProblem(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _design() async {
    final changed = await showAiDesignSheet(context, document: _doc, onDescribe: widget.onDescribe);
    if (changed != null && mounted) {
      setState(() => _doc = changed);
      _loadPreview();
    }
  }

  Future<void> _email() => showAiEmailSheet(context, document: _doc);

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this document?'),
        content: Text('"${_doc.title}" is removed from your documents. The chat message stays.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Keep it')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await _repo.deleteDocument(_doc.id);
      if (mounted) setState(() => _gone = true);
      Toaster.success('Document deleted.');
    } catch (e) {
      Toaster.error(aiProblem(e));
    }
  }

  /// The file types in the order people look for them.
  List<AiDocFormat> get _ordered {
    final list = [..._doc.formats];
    int rank(String ext) {
      final i = aiFormatOrder.indexOf(ext);
      return i < 0 ? 99 : i;
    }

    list.sort((a, b) => rank(a.ext).compareTo(rank(b.ext)));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_gone) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('Document deleted.', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
      );
    }
    final studio = ref.watch(aiStudioProvider);
    final theme = studio.view?.theme(_doc.theme);
    final accent = aiColor(_doc.design['accent']?.toString(), theme == null ? p.primary : aiColor(theme.accent, p.primary));
    final preferred = studio.text('doc.defaultFormat', fallback: 'pdf');
    final formats = _ordered;
    final main = formats.where((f) => f.ext == preferred).isNotEmpty
        ? formats.firstWhere((f) => f.ext == preferred)
        : (formats.isEmpty ? null : formats.first);
    final quick = [for (final f in formats) if (main == null || f.ext != main.ext) f].take(3).toList();
    final emailOk = studio.view?.emailAvailable ?? true;

    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 470;
        final thumb = _Thumb(bytes: _preview, loading: _previewLoading, missing: _previewMissing, accent: accent, pages: _doc.pages);
        final details = _details(context, p, theme, accent, main, quick, formats, emailOk);
        return Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(p.radius + 2),
            border: Border.all(color: tint(accent, 0.55)),
          ),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 132, child: thumb),
                    const SizedBox(width: 16),
                    Expanded(child: details),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(child: SizedBox(width: 150, child: thumb)),
                    const SizedBox(height: 14),
                    details,
                  ],
                ),
        );
      },
    );
  }

  Widget _details(BuildContext context, GarbigoPalette p, AiTheme? theme, Color accent, AiDocFormat? main,
      List<AiDocFormat> quick, List<AiDocFormat> all, bool emailOk) {
    final facts = <String>[
      '${_doc.pages} ${_doc.pages == 1 ? 'page' : 'pages'}',
      if (_doc.rows > 0) '${_doc.rows} rows',
      if (theme != null) theme.name,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AiPill('Document', color: accent, icon: Icons.description_outlined),
            const Spacer(),
            IconButton(
              tooltip: 'Delete document',
              visualDensity: VisualDensity.compact,
              onPressed: _delete,
              icon: Icon(Icons.delete_outline, size: 19, color: p.textMuted),
            ),
          ],
        ),
        Text(
          _doc.title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: p.textStrong, fontSize: 17, fontWeight: FontWeight.w700, fontFamily: p.displayFont, height: 1.25),
        ),
        const SizedBox(height: 4),
        Text(facts.join('  ·  '), style: TextStyle(color: p.textMuted, fontSize: 12.5)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (main != null)
              FilledButton.icon(
                onPressed: _busy == null ? () => _download(main.ext) : null,
                icon: _busy == main.ext ? _spinner(p.onPrimary) : Icon(aiFormatIcon(main.ext), size: 18),
                label: Text('Download ${main.label.isEmpty ? main.ext.toUpperCase() : main.label}'),
              ),
            for (final f in quick)
              OutlinedButton.icon(
                onPressed: _busy == null ? () => _download(f.ext) : null,
                icon: _busy == f.ext ? _spinner(p.primary) : Icon(aiFormatIcon(f.ext), size: 17, color: aiFormatColor(f.ext, p)),
                label: Text(f.ext.toUpperCase()),
              ),
            if (all.length > 1 + quick.length)
              PopupMenuButton<String>(
                tooltip: 'All file types',
                enabled: _busy == null,
                onSelected: _download,
                itemBuilder: (context) => [
                  for (final f in all)
                    PopupMenuItem<String>(
                      value: f.ext,
                      child: Row(
                        children: [
                          Icon(aiFormatIcon(f.ext), size: 18, color: aiFormatColor(f.ext, p)),
                          const SizedBox(width: 10),
                          Text(f.label.isEmpty ? f.ext.toUpperCase() : f.label),
                          const SizedBox(width: 8),
                          Text('.${f.ext}', style: TextStyle(color: p.textMuted, fontSize: 12)),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(p.radius),
                    border: Border.all(color: p.outline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.more_horiz, size: 18, color: p.textMuted),
                      const SizedBox(width: 6),
                      Text('${all.length} file types', style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 4,
          runSpacing: 0,
          children: [
            if (emailOk)
              TextButton.icon(onPressed: _email, icon: const Icon(Icons.outgoing_mail, size: 18), label: const Text('Email this')),
            TextButton.icon(onPressed: _design, icon: const Icon(Icons.palette_outlined, size: 18), label: const Text('Change design')),
          ],
        ),
      ],
    );
  }

  Widget _spinner(Color color) => SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: color));
}

/// The picture of the first page, with a plain stand in while it loads or when the service cannot draw it.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.bytes, required this.loading, required this.missing, required this.accent, required this.pages});

  final Uint8List? bytes;
  final bool loading;
  final bool missing;
  final Color accent;
  final int pages;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AspectRatio(
      aspectRatio: 0.707,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: p.outline),
          boxShadow: [BoxShadow(color: tint(Colors.black, 0.16), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        clipBehavior: Clip.antiAlias,
        child: bytes != null
            ? Image.memory(bytes!, fit: BoxFit.cover, gaplessPlayback: true)
            : Center(
                child: loading
                    ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: accent))
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.description_outlined, size: 34, color: accent),
                          const SizedBox(height: 6),
                          Text(
                            missing ? 'No preview' : '',
                            style: const TextStyle(color: Color(0xFF6B7280), fontSize: 11),
                          ),
                        ],
                      ),
              ),
      ),
    );
  }
}
