import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/ai/data/ai_studio_repository.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_studio_provider.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the design picker for a document. Returns the document with its new design when the person applies it.
Future<AiDocument?> showAiDesignSheet(
  BuildContext context, {
  required AiDocument document,
  required void Function(String text) onDescribe,
}) {
  return showModalBottomSheet<AiDocument>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 980),
    builder: (sheetContext) => _DesignSheet(document: document, onDescribe: onDescribe),
  );
}

const List<String> _accents = [
  '#0E5A3A',
  '#1F6FEB',
  '#7C3AED',
  '#C2410C',
  '#B91C1C',
  '#0F766E',
  '#111827',
  '#D97706',
];

class _DesignSheet extends ConsumerStatefulWidget {
  const _DesignSheet({required this.document, required this.onDescribe});

  final AiDocument document;
  final void Function(String text) onDescribe;

  @override
  ConsumerState<_DesignSheet> createState() => _DesignSheetState();
}

class _DesignSheetState extends ConsumerState<_DesignSheet> {
  late String _theme = widget.document.theme;
  late String _accent = (widget.document.design['accent'] ?? '').toString();
  late String _font = (widget.document.design['font'] ?? '').toString();
  late String _layout = (widget.document.design['layout'] ?? '').toString();
  late String _table = (widget.document.design['tableLook'] ?? '').toString();
  late String _orientation = (widget.document.design['orientation'] ?? 'portrait').toString();
  late bool _cover = widget.document.design['cover'] == true;
  late bool _numbers = widget.document.design['pageNumbers'] != false;
  final TextEditingController _hex = TextEditingController();
  final TextEditingController _describe = TextEditingController();

  Uint8List? _preview;
  bool _loading = true;
  bool _saving = false;
  Timer? _debounce;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _hex.text = _accent;
    if (ref.read(aiStudioProvider).view == null) ref.read(aiStudioProvider.notifier).load();
    _refresh(now: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _hex.dispose();
    _describe.dispose();
    super.dispose();
  }

  AiStudioRepository get _repo => ref.read(aiStudioRepositoryProvider);

  Map<String, String> get _look => {
        'theme': _theme,
        if (_accent.isNotEmpty) 'accent': _accent,
        if (_font.isNotEmpty) 'font': _font,
        if (_layout.isNotEmpty) 'layout': _layout,
        if (_table.isNotEmpty) 'tableLook': _table,
        if (_orientation.isNotEmpty) 'orientation': _orientation,
        'cover': _cover.toString(),
        'pageNumbers': _numbers.toString(),
      };

  Map<String, dynamic> get _design => {
        if (_accent.isNotEmpty) 'accent': _accent,
        if (_font.isNotEmpty) 'font': _font,
        if (_layout.isNotEmpty) 'layout': _layout,
        if (_table.isNotEmpty) 'tableLook': _table,
        if (_orientation.isNotEmpty) 'orientation': _orientation,
        'cover': _cover,
        'pageNumbers': _numbers,
      };

  /// Draws the preview again a moment after the last change, so dragging through choices does not flood the service.
  void _refresh({bool now = false}) {
    _debounce?.cancel();
    if (!now && mounted) setState(() => _loading = true);
    _debounce = Timer(now ? Duration.zero : const Duration(milliseconds: 450), () async {
      final version = ++_version;
      try {
        final bytes = await _repo.preview(widget.document.id, width: 520, look: _look);
        if (!mounted || version != _version) return;
        setState(() {
          _preview = bytes ?? _preview;
          _loading = false;
        });
      } catch (_) {
        if (!mounted || version != _version) return;
        setState(() => _loading = false);
      }
    });
  }

  void _change(VoidCallback change) {
    setState(change);
    _refresh();
  }

  void _pickTheme(AiTheme t) {
    _change(() {
      _theme = t.id;
      _accent = t.accent;
      _font = t.font;
      _layout = t.layout;
      _hex.text = t.accent;
    });
  }

  Future<void> _apply() async {
    setState(() => _saving = true);
    try {
      final updated = await _repo.restyle(widget.document.id, theme: _theme, design: _design);
      if (mounted) Navigator.pop(context, updated);
      Toaster.success('The design was changed.');
    } catch (e) {
      Toaster.error(aiProblem(e));
      if (mounted) setState(() => _saving = false);
    }
  }

  void _ask() {
    final text = _describe.text.trim();
    if (text.isEmpty) return;
    Navigator.pop(context);
    widget.onDescribe('Change the design of my document "${widget.document.title}" (document id ${widget.document.id}): $text');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final view = ref.watch(aiStudioProvider).view;
    final themes = view?.themes ?? const <AiTheme>[];
    final custom = view?.allowCustomDesign ?? true;
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 760;

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(p, 'Style'),
        if (themes.isEmpty)
          Text('Loading the styles...', style: TextStyle(color: p.textMuted, fontSize: 12.5))
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [for (final t in themes) AiThemeTile(theme: t, selected: t.id == _theme, onTap: () => _pickTheme(t))],
          ),
        if (custom) ...[
          const SizedBox(height: 18),
          _label(p, 'Accent colour'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final c in _accents)
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _change(() {
                    _accent = c;
                    _hex.text = c;
                  }),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: aiColor(c, p.primary),
                      shape: BoxShape.circle,
                      border: Border.all(color: _accent.toUpperCase() == c ? p.textStrong : p.outline, width: _accent.toUpperCase() == c ? 3 : 1),
                    ),
                  ),
                ),
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _hex,
                  maxLength: 7,
                  decoration: const InputDecoration(hintText: '#RRGGBB', counterText: '', isDense: true),
                  onChanged: (v) {
                    final t = v.trim();
                    if (RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(t)) _change(() => _accent = t.toUpperCase());
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _choices(p, 'Typeface', _typefaces.keys.toList(), _font, (v) => _change(() => _font = v), labels: _typefaces),
          Padding(
            padding: const EdgeInsets.only(left: 78, bottom: 12),
            child: Text(
              'Word, Excel, web pages and emails use the exact font. PDF and pictures draw the nearest standard face: sans, serif or mono.',
              style: TextStyle(color: p.textMuted, fontSize: 11.5),
            ),
          ),
          _choices(p, 'Title', const ['band', 'plain', 'centered'], _layout, (v) => _change(() => _layout = v)),
          _choices(p, 'Tables', const ['filled', 'ruled', 'grid'], _table, (v) => _change(() => _table = v)),
          _choices(p, 'Page', const ['portrait', 'landscape'], _orientation, (v) => _change(() => _orientation = v)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 18,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(value: _cover, onChanged: (v) => _change(() => _cover = v)),
                  const SizedBox(width: 4),
                  const Text('Cover page'),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(value: _numbers, onChanged: (v) => _change(() => _numbers = v)),
                  const SizedBox(width: 4),
                  const Text('Page numbers'),
                ],
              ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        _label(p, 'Or describe the look you want'),
        TextField(
          controller: _describe,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'For example: dark and serious, serif font, with a cover page',
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _ask,
            icon: const Icon(Icons.auto_awesome, size: 17),
            label: const Text('Ask the assistant to do it'),
          ),
        ),
      ],
    );

    final preview = _Preview(bytes: _preview, loading: _loading);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: size.height * 0.92),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Design of this document',
                      style: TextStyle(color: p.textStrong, fontSize: 18, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 290, child: SingleChildScrollView(child: preview)),
                          const SizedBox(width: 24),
                          Expanded(child: SingleChildScrollView(child: controls)),
                        ],
                      )
                    : SingleChildScrollView(
                        child: Column(
                          children: [
                            SizedBox(width: 220, child: preview),
                            const SizedBox(height: 18),
                            controls,
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving ? null : _apply,
                    child: _saving
                        ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                        : const Text('Use this design'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(GarbigoPalette p, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w700)),
      );

  /// The typefaces the service offers, in the order it lists them, with the name people see.
  static const Map<String, String> _typefaces = {
    'sans': 'Sans',
    'calibri': 'Calibri',
    'segoe': 'Segoe UI',
    'verdana': 'Verdana',
    'trebuchet': 'Trebuchet',
    'century': 'Century Gothic',
    'serif': 'Serif',
    'georgia': 'Georgia',
    'cambria': 'Cambria',
    'garamond': 'Garamond',
    'palatino': 'Palatino',
    'mono': 'Mono',
    'consolas': 'Consolas',
  };

  Widget _choices(GarbigoPalette p, String title, List<String> options, String value, void Function(String) onPick,
      {Map<String, String>? labels}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(width: 78, child: Text(title, style: TextStyle(color: p.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600))),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final o in options)
                  ChoiceChip(
                    label: Text(labels?[o] ?? (o[0].toUpperCase() + o.substring(1))),
                    selected: value == o,
                    onSelected: (_) => onPick(o),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.bytes, required this.loading});

  final Uint8List? bytes;
  final bool loading;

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
          boxShadow: [BoxShadow(color: tint(Colors.black, 0.18), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (bytes != null)
              Image.memory(bytes!, fit: BoxFit.cover, gaplessPlayback: true)
            else
              Center(child: Icon(Icons.description_outlined, size: 40, color: p.textMuted)),
            if (loading)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: tint(Colors.black, 0.55), shape: BoxShape.circle),
                  child: const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
