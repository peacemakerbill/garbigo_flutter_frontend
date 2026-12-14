import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_ui.dart';
import 'package:material_ui/material_ui.dart';

/// True when two settings values are the same thing, including lists.
bool aiSameValue(Object? a, Object? b) {
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].toString() != b[i].toString()) return false;
    }
    return true;
  }
  if (a is num && b is num) return a == b;
  return (a ?? '').toString() == (b ?? '').toString();
}

String _title(String s) => s.isEmpty ? 'Default' : s[0].toUpperCase() + s.substring(1).toLowerCase();

/// A tab the editor adds next to the groups of fields, for things that are not a plain setting.
class AiExtraTab {
  const AiExtraTab({required this.title, required this.icon, required this.builder});

  final String title;
  final IconData icon;
  final WidgetBuilder builder;
}

/// Draws one setting by its type. The service describes the field, so a new setting needs no new screen.
class AiFieldTile extends StatefulWidget {
  const AiFieldTile({
    super.key,
    required this.field,
    required this.value,
    required this.onChanged,
    this.changed = false,
    this.themes = const [],
    this.tools = const [],
  });

  final AiField field;
  final Object? value;

  /// Called with the new value. A null value means "go back to the default".
  final void Function(Object? value) onChanged;
  final bool changed;
  final List<AiTheme> themes;
  final List<AiAdminTool> tools;

  @override
  State<AiFieldTile> createState() => _AiFieldTileState();
}

class _AiFieldTileState extends State<AiFieldTile> {
  late final TextEditingController _text = TextEditingController(text: _shown());
  final TextEditingController _add = TextEditingController();
  final TextEditingController _search = TextEditingController();

  String _shown() => widget.value == null ? '' : widget.value.toString();

  @override
  void didUpdateWidget(AiFieldTile old) {
    super.didUpdateWidget(old);
    // Only follow a change that came from outside (a reset), never the person's own typing.
    final type = widget.field.type;
    if ((type == 'text' || type == 'longtext' || type == 'int' || type == 'color') && _text.text != _shown()) {
      final typed = type == 'int' ? int.tryParse(_text.text) : _text.text;
      if (!aiSameValue(typed, widget.value)) _text.text = _shown();
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _add.dispose();
    _search.dispose();
    super.dispose();
  }

  List<String> get _list => [for (final v in (widget.value as List? ?? const [])) v.toString()];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = widget.field;
    final boolRow = f.type == 'bool';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(p.radius),
        border: Border.all(color: widget.changed ? tint(p.primary, 0.6) : p.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(f.label, style: TextStyle(color: p.textStrong, fontSize: 14.5, fontWeight: FontWeight.w700)),
                        if (widget.changed) const AiPill('Changed'),
                        if (f.fromEnvironment) AiPill('Starts from the server setting', color: p.textMuted),
                      ],
                    ),
                    if (f.help.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(f.help, style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4)),
                    ],
                  ],
                ),
              ),
              if (boolRow)
                Switch(value: widget.value == true, onChanged: (v) => widget.onChanged(v)),
              if (widget.changed && !boolRow)
                IconButton(
                  tooltip: 'Back to the default',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.onChanged(null),
                  icon: Icon(Icons.restart_alt, size: 20, color: p.textMuted),
                ),
            ],
          ),
          if (!boolRow) const SizedBox(height: 10),
          if (!boolRow) _input(context, p, f),
        ],
      ),
    );
  }

  Widget _input(BuildContext context, GarbigoPalette p, AiField f) {
    switch (f.type) {
      case 'int':
        return Row(
          children: [
            SizedBox(
              width: 140,
              child: TextField(
                controller: _text,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(isDense: true),
                onChanged: (v) {
                  final n = int.tryParse(v.trim());
                  if (n != null) widget.onChanged(n);
                },
              ),
            ),
            const SizedBox(width: 12),
            if (f.min != null && f.max != null)
              Text('From ${f.min} to ${f.max}', style: TextStyle(color: p.textMuted, fontSize: 12)),
          ],
        );
      case 'text':
      case 'longtext':
        final long = f.type == 'longtext';
        return TextField(
          controller: _text,
          minLines: long ? 3 : 1,
          maxLines: long ? 8 : 1,
          maxLength: f.maxLength != null && f.maxLength! > 0 ? f.maxLength : null,
          decoration: const InputDecoration(isDense: true),
          onChanged: (v) => widget.onChanged(v),
        );
      case 'color':
        return _colorInput(p);
      case 'enum':
        return _enumInput(p, f);
      case 'list':
        return f.options.isEmpty ? _freeList(p) : _choiceList(p, f);
      case 'tools':
        return _toolList(p);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _colorInput(GarbigoPalette p) {
    const presets = ['#0E5A3A', '#1F6FEB', '#7C3AED', '#C2410C', '#B91C1C', '#0F766E', '#111827', '#D97706'];
    final current = (widget.value ?? '').toString().toUpperCase();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ChoiceChip(
          label: const Text('Use the style colour'),
          selected: current.isEmpty,
          onSelected: (_) {
            _text.text = '';
            widget.onChanged('');
          },
        ),
        for (final c in presets)
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              _text.text = c;
              widget.onChanged(c);
            },
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: aiColor(c, p.primary),
                shape: BoxShape.circle,
                border: Border.all(color: current == c ? p.textStrong : p.outline, width: current == c ? 3 : 1),
              ),
            ),
          ),
        SizedBox(
          width: 110,
          child: TextField(
            controller: _text,
            maxLength: 7,
            decoration: const InputDecoration(hintText: '#RRGGBB', counterText: '', isDense: true),
            onChanged: (v) {
              final t = v.trim();
              if (t.isEmpty) {
                widget.onChanged('');
              } else if (RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(t)) {
                widget.onChanged(t.toUpperCase());
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _enumInput(GarbigoPalette p, AiField f) {
    final current = (widget.value ?? '').toString();
    final isTheme = widget.themes.isNotEmpty && f.options.every((o) => widget.themes.any((t) => t.id == o));
    if (isTheme) {
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final t in widget.themes)
            if (f.options.contains(t.id))
              AiThemeTile(theme: t, selected: current == t.id, onTap: () => widget.onChanged(t.id)),
        ],
      );
    }
    final fileTypes = f.key.toLowerCase().contains('format');
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final o in f.options)
          ChoiceChip(
            label: Text(fileTypes ? o.toUpperCase() : _optionLabel(f, o)),
            selected: current == o,
            onSelected: (_) => widget.onChanged(o),
          ),
      ],
    );
  }

  String _optionLabel(AiField f, String o) {
    if (widget.themes.isNotEmpty) {
      for (final t in widget.themes) {
        if (t.id == o) return t.name;
      }
    }
    if (f.key.toLowerCase().contains('format')) return o.toUpperCase();
    if (f.key == 'doc.font') {
      final name = _fontNames[o];
      if (name != null) return name;
    }
    return _title(o);
  }

  static const Map<String, String> _fontNames = {
    'segoe': 'Segoe UI',
    'century': 'Century Gothic',
    'trebuchet': 'Trebuchet',
  };

  Widget _choiceList(GarbigoPalette p, AiField f) {
    final chosen = _list;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final o in f.options)
          FilterChip(
            label: Text(_optionLabel(f, o)),
            selected: chosen.contains(o),
            onSelected: (on) {
              final next = [...chosen];
              if (on) {
                if (!next.contains(o)) next.add(o);
              } else {
                next.remove(o);
              }
              widget.onChanged(next);
            },
          ),
      ],
    );
  }

  Widget _freeList(GarbigoPalette p) {
    final items = _list;
    void add() {
      final v = _add.text.trim().toLowerCase();
      if (v.isEmpty || items.contains(v)) return;
      widget.onChanged([...items, v]);
      _add.clear();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (items.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final i in items)
                InputChip(
                  label: Text(i),
                  onDeleted: () => widget.onChanged([...items]..remove(i)),
                ),
            ],
          ),
        if (items.isNotEmpty) const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _add,
                decoration: const InputDecoration(hintText: 'Add one, for example example.com', isDense: true),
                onSubmitted: (_) => add(),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: add, child: const Text('Add')),
          ],
        ),
      ],
    );
  }

  Widget _toolList(GarbigoPalette p) {
    final off = _list;
    final query = _search.text.trim().toLowerCase();
    final all = widget.tools;
    final shown = [
      for (final t in all)
        if (query.isEmpty || t.name.toLowerCase().contains(query) || t.description.toLowerCase().contains(query)) t,
    ];
    if (all.isEmpty) {
      return Text('The list of tools could not be loaded.', style: TextStyle(color: p.textMuted, fontSize: 12.5));
    }
    Color riskColor(String r) => r == 'MONEY' ? p.warning : (r == 'WRITE' ? p.secondary : p.primary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          off.isEmpty ? 'Every tool is on.' : '${off.length} switched off.',
          style: TextStyle(color: p.textMuted, fontSize: 12.5),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _search,
          decoration: const InputDecoration(hintText: 'Search the tools', prefixIcon: Icon(Icons.search), isDense: true),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 340),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final t = shown[i];
              final on = !off.contains(t.name);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(t.name, style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w600, fontFamily: 'monospace')),
                              AiPill(t.risk == 'MONEY' ? 'Money' : (t.risk == 'WRITE' ? 'Asks first' : (t.risk == 'READ' ? 'Reads' : 'Runs at once')), color: riskColor(t.risk)),
                            ],
                          ),
                          Text(
                            t.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: on,
                      onChanged: (v) {
                        final next = [...off];
                        if (v) {
                          next.remove(t.name);
                        } else if (!next.contains(t.name)) {
                          next.add(t.name);
                        }
                        widget.onChanged(next);
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
