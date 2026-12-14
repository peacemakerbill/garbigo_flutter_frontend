import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_settings_form.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_ui.dart';
import 'package:material_ui/material_ui.dart';

IconData _groupIcon(String group) {
  switch (group.toLowerCase()) {
    case 'general':
      return Icons.tune;
    case 'model':
      return Icons.psychology_outlined;
    case 'access':
      return Icons.shield_outlined;
    case 'limits':
      return Icons.speed;
    case 'documents':
      return Icons.description_outlined;
    case 'email':
      return Icons.mail_outline;
    case 'assistant':
      return Icons.smart_toy_outlined;
    case 'app':
      return Icons.phone_iphone;
    default:
      return Icons.settings_outlined;
  }
}

/// The settings screen body, drawn from the field list the service sends: groups on the side (or on top on a phone), a
/// card for every setting, and a bar that appears when something changed. Used for the personal settings and for the
/// administrator's.
class AiSettingsEditor extends StatefulWidget {
  const AiSettingsEditor({
    super.key,
    required this.view,
    required this.saving,
    required this.onSave,
    required this.onResetAll,
    this.changedKeys = const [],
    this.tools = const [],
    this.extraTabs = const [],
    this.header,
    this.resetLabel = 'Reset everything to the defaults',
    this.resetWarning = 'Every setting here goes back to its default.',
  });

  final AiSettingsView view;
  final bool saving;

  /// Saves the changes. A null value goes back to the default. Returns the problem, or null when it worked.
  final Future<String?> Function(Map<String, dynamic> changes) onSave;
  final Future<String?> Function() onResetAll;

  /// Keys already changed from the default on the server, so they can be marked.
  final List<String> changedKeys;
  final List<AiAdminTool> tools;
  final List<AiExtraTab> extraTabs;
  final Widget? header;
  final String resetLabel;
  final String resetWarning;

  @override
  State<AiSettingsEditor> createState() => _AiSettingsEditorState();
}

class _AiSettingsEditorState extends State<AiSettingsEditor> {
  final Map<String, Object?> _draft = <String, Object?>{};
  final TextEditingController _search = TextEditingController();
  int _tab = 0;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<String> get _groups {
    final seen = <String>[];
    for (final f in widget.view.fields) {
      if (!seen.contains(f.group)) seen.add(f.group);
    }
    return seen;
  }

  int get _tabCount => _groups.length + widget.extraTabs.length;

  Object? _value(AiField f) {
    if (_draft.containsKey(f.key)) {
      final d = _draft[f.key];
      return d ?? (f.defaultValue ?? widget.view.values[f.key]);
    }
    return widget.view.values[f.key];
  }

  bool _isChanged(AiField f) {
    if (_draft.containsKey(f.key)) {
      final d = _draft[f.key];
      if (d == null) return false;
      return f.defaultValue == null || !aiSameValue(d, f.defaultValue);
    }
    if (widget.changedKeys.contains(f.key)) return true;
    if (widget.changedKeys.isNotEmpty || f.defaultValue == null) return false;
    return !aiSameValue(widget.view.values[f.key], f.defaultValue);
  }

  void _set(AiField f, Object? value) {
    setState(() {
      // Going back to what the server already has is not a change.
      if (value != null && aiSameValue(value, widget.view.values[f.key])) {
        _draft.remove(f.key);
      } else {
        _draft[f.key] = value;
      }
    });
  }

  Future<void> _save() async {
    final changes = Map<String, dynamic>.from(_draft);
    final problem = await widget.onSave(changes);
    if (!mounted) return;
    if (problem == null) {
      setState(_draft.clear);
      Toaster.success('Saved.');
    } else {
      Toaster.error(problem);
    }
  }

  Future<void> _resetAll() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(widget.resetLabel),
        content: Text(widget.resetWarning),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Keep my settings')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Reset')),
        ],
      ),
    );
    if (sure != true) return;
    final problem = await widget.onResetAll();
    if (!mounted) return;
    if (problem == null) {
      setState(_draft.clear);
      Toaster.success('Back to the defaults.');
    } else {
      Toaster.error(problem);
    }
  }

  int _changedIn(String group) {
    var n = 0;
    for (final f in widget.view.fields) {
      if (f.group == group && _isChanged(f)) n++;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final groups = _groups;
    if (_tab >= _tabCount) _tab = 0;

    final nav = <_NavItem>[
      for (var i = 0; i < groups.length; i++) _NavItem(groups[i], _groupIcon(groups[i]), _changedIn(groups[i])),
      for (final e in widget.extraTabs) _NavItem(e.title, e.icon, 0),
    ];

    final searching = _query.isNotEmpty;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.header != null) widget.header!,
        TextField(
          controller: _search,
          decoration: InputDecoration(
            hintText: 'Search the settings',
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  ),
          ),
          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        ),
        const SizedBox(height: 14),
        if (searching)
          ..._tiles(p, [
            for (final f in widget.view.fields)
              if (f.label.toLowerCase().contains(_query) || f.help.toLowerCase().contains(_query) || f.key.toLowerCase().contains(_query)) f,
          ])
        else if (_tab < groups.length)
          ..._tiles(p, [for (final f in widget.view.fields) if (f.group == groups[_tab]) f])
        else
          widget.extraTabs[_tab - groups.length].builder(context),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: widget.saving ? null : _resetAll,
            icon: Icon(Icons.restart_alt, size: 18, color: p.danger),
            label: Text(widget.resetLabel, style: TextStyle(color: p.danger)),
          ),
        ),
        const SizedBox(height: 90),
      ],
    );

    final body = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 236,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
                  children: [
                    for (var i = 0; i < nav.length; i++)
                      _NavTile(
                        item: nav[i],
                        selected: !searching && i == _tab,
                        onTap: () => setState(() {
                          _tab = i;
                          _search.clear();
                          _query = '';
                        }),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(8, 16, 20, 16),
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 860), child: content),
                ),
              ),
            ],
          )
        : Column(
            children: [
              SizedBox(
                height: 54,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  children: [
                    for (var i = 0; i < nav.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          avatar: Icon(nav[i].icon, size: 16),
                          label: Text(nav[i].changed > 0 ? '${nav[i].title} (${nav[i].changed})' : nav[i].title),
                          selected: !searching && i == _tab,
                          onSelected: (_) => setState(() {
                            _tab = i;
                            _search.clear();
                            _query = '';
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: content,
                ),
              ),
            ],
          );

    return Stack(
      children: [
        Positioned.fill(child: body),
        if (_draft.isNotEmpty)
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(p.radius + 4),
                    border: Border.all(color: tint(p.primary, 0.6)),
                    boxShadow: [BoxShadow(color: tint(Colors.black, 0.2), blurRadius: 18, offset: const Offset(0, 6))],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_draft.length} unsaved ${_draft.length == 1 ? 'change' : 'changes'}',
                          style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),
                      TextButton(onPressed: widget.saving ? null : () => setState(_draft.clear), child: const Text('Discard')),
                      const SizedBox(width: 6),
                      FilledButton.icon(
                        onPressed: widget.saving ? null : _save,
                        icon: widget.saving
                            ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                            : const Icon(Icons.check, size: 18),
                        label: const Text('Save changes'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _tiles(GarbigoPalette p, List<AiField> fields) {
    if (fields.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text('Nothing matches.', style: TextStyle(color: p.textMuted)),
        ),
      ];
    }
    return [
      for (final f in fields)
        AiFieldTile(
          key: ValueKey(f.key),
          field: f,
          value: _value(f),
          changed: _isChanged(f),
          themes: widget.view.themes,
          tools: widget.tools,
          onChanged: (v) => _set(f, v),
        ),
    ];
  }
}

class _NavItem {
  const _NavItem(this.title, this.icon, this.changed);

  final String title;
  final IconData icon;
  final int changed;
}

class _NavTile extends StatelessWidget {
  const _NavTile({required this.item, required this.selected, required this.onTap});

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(p.radius),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? tint(p.primary, 0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(p.radius),
          ),
          child: Row(
            children: [
              Icon(item.icon, size: 19, color: selected ? p.primary : p.textMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.title,
                  style: TextStyle(
                    color: selected ? p.primary : p.textStrong,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
              ),
              if (item.changed > 0) AiPill('${item.changed}'),
            ],
          ),
        ),
      ),
    );
  }
}
