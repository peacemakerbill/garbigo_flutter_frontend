import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/ai/data/ai_studio_repository.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_studio_provider.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the form that emails a document, with any file types attached.
Future<void> showAiEmailSheet(BuildContext context, {required AiDocument document}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
      child: _EmailSheet(document: document),
    ),
  );
}

const Map<String, String> _templates = {
  'letter': 'Letter',
  'document': 'Document',
  'report': 'Report',
  'notice': 'Notice',
};

class _EmailSheet extends ConsumerStatefulWidget {
  const _EmailSheet({required this.document});

  final AiDocument document;

  @override
  ConsumerState<_EmailSheet> createState() => _EmailSheetState();
}

class _EmailSheetState extends ConsumerState<_EmailSheet> {
  final TextEditingController _to = TextEditingController();
  late final TextEditingController _subject = TextEditingController(text: widget.document.title);
  late final TextEditingController _body = TextEditingController(
    text: 'Hello,\n\nPlease find "${widget.document.title}" attached.\n\nKind regards',
  );
  final Set<String> _formats = <String>{};
  String _template = '';
  bool _copyMe = false;
  bool _sending = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    final view = ref.read(aiStudioProvider).view;
    final preferred = view?.text('doc.defaultFormat', fallback: 'pdf') ?? 'pdf';
    final has = widget.document.format(preferred) != null;
    _formats.add(has ? preferred : (widget.document.formats.isEmpty ? 'pdf' : widget.document.formats.first.ext));
    _template = view?.text('mail.template') ?? '';
    _copyMe = view?.flag('mail.copyMe') ?? false;
  }

  @override
  void dispose() {
    _to.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  List<String> get _recipients => _to.text
      .split(RegExp(r'[,;\s]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  Future<void> _send() async {
    final to = _recipients;
    if (to.isEmpty) {
      setState(() => _problem = 'Add at least one email address, or type "me" to send it to yourself.');
      return;
    }
    if (_formats.isEmpty) {
      setState(() => _problem = 'Choose at least one file type to attach.');
      return;
    }
    setState(() {
      _sending = true;
      _problem = null;
    });
    try {
      final message = await ref.read(aiStudioRepositoryProvider).emailDocument(
            widget.document.id,
            to: to,
            subject: _subject.text.trim().isEmpty ? widget.document.title : _subject.text.trim(),
            body: _body.text.trim(),
            formats: _formats.toList(),
            template: _template,
            copyMe: _copyMe,
          );
      if (mounted) Navigator.pop(context);
      Toaster.success(message);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _problem = aiProblem(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final formats = [...widget.document.formats]
      ..sort((a, b) {
        int rank(String e) {
          final i = aiFormatOrder.indexOf(e);
          return i < 0 ? 99 : i;
        }

        return rank(a.ext).compareTo(rank(b.ext));
      });
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Email this document',
              style: TextStyle(color: p.textStrong, fontSize: 18, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
            ),
            const SizedBox(height: 4),
            Text(
              'It is sent from the Garbigo mail account and says it was sent with Garbigo AI on your behalf. Replies come to you.',
              style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _to,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'To', hintText: 'name@example.com, other@example.com, or me'),
            ),
            const SizedBox(height: 10),
            TextField(controller: _subject, decoration: const InputDecoration(labelText: 'Subject')),
            const SizedBox(height: 10),
            TextField(
              controller: _body,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(labelText: 'Message', alignLabelWithHint: true),
            ),
            const SizedBox(height: 14),
            Text('Attach', style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in formats)
                  FilterChip(
                    avatar: Icon(aiFormatIcon(f.ext), size: 16, color: aiFormatColor(f.ext, p)),
                    label: Text(f.ext.toUpperCase()),
                    selected: _formats.contains(f.ext),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _formats.add(f.ext);
                      } else {
                        _formats.remove(f.ext);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Email style', style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in _templates.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _template == e.key,
                    onSelected: (_) => setState(() => _template = e.key),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Switch(value: _copyMe, onChanged: (v) => setState(() => _copyMe = v)),
                const SizedBox(width: 6),
                const Text('Send me a copy'),
              ],
            ),
            if (_problem != null) ...[
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline, size: 18, color: p.danger),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_problem!, style: TextStyle(color: p.danger, fontSize: 13, height: 1.4))),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: _sending ? null : () => Navigator.pop(context), child: const Text('Cancel')),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                      : const Icon(Icons.send, size: 17),
                  label: const Text('Send email'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
