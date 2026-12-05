import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/admin/messenger_storage.dart';
import 'package:material_ui/material_ui.dart';

typedef BrowseFolders = Future<FolderListing> Function(String? path);
typedef CreateFolder = Future<FolderListing> Function(String parent, String name);

String _trimSlash(String v) {
  var t = v.trim();
  while (t.length > 1 && t.endsWith('/')) {
    t = t.substring(0, t.length - 1);
  }
  return t;
}

/// "/data/recordings/team" inside "/data/recordings" is "team", and the folder itself is "".
String _relative(String base, String full) {
  final b = _trimSlash(base);
  final f = _trimSlash(full);
  if (f == b) return '';
  if (f.startsWith('$b/')) return f.substring(b.length + 1);
  return f;
}

/// A text field for a folder on the server, with a button that opens the folder picker. The path can still be typed.
///
/// The picker shows the server's own folders, not the folders of the device the app runs on, because the files are kept
/// on the server. It only shows folders the server allows. With [relativeTo] the field holds a folder inside another one,
/// and the picker cannot leave that folder.
class FolderField extends StatelessWidget {
  const FolderField({
    super.key,
    required this.label,
    required this.controller,
    required this.browse,
    required this.create,
    this.enabled = true,
    this.hint,
    this.helper,
    this.relativeTo,
  });

  final String label;
  final TextEditingController controller;
  final BrowseFolders browse;
  final CreateFolder create;
  final bool enabled;
  final String? hint;
  final String? helper;

  /// The folder this one is inside, read when the picker opens. Null means the field holds a full path.
  final String Function()? relativeTo;

  Future<void> _open(BuildContext context) async {
    final relative = relativeTo != null;
    final base = relative ? _trimSlash(relativeTo!()) : '';
    if (relative && base.isEmpty) {
      Toaster.show('Choose the folder above first.', kind: ToastKind.error);
      return;
    }
    final typed = controller.text.trim();
    final String? start;
    if (relative) {
      start = typed.isEmpty ? base : '$base/${_trimSlash(typed)}';
    } else {
      start = typed.isEmpty ? null : typed;
    }
    final picked = await showFolderPicker(context, title: label, browse: browse, create: create, start: start, floor: relative ? base : null);
    if (picked == null) return;
    controller.text = relative ? _relative(base, picked) : picked;
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        helperMaxLines: 5,
        suffixIcon: IconButton(
          tooltip: 'Browse folders',
          icon: const Icon(Icons.folder_open_outlined),
          onPressed: enabled ? () => _open(context) : null,
        ),
      ),
    );
  }
}

/// Opens the folder picker and returns the full path of the folder chosen, or null when it is closed without choosing.
Future<String?> showFolderPicker(
  BuildContext context, {
  required String title,
  required BrowseFolders browse,
  required CreateFolder create,
  String? start,
  String? floor,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
        child: _FolderSheet(title: title, browse: browse, create: create, start: start, floor: floor),
      ),
    ),
  );
}

class _FolderSheet extends StatefulWidget {
  const _FolderSheet({required this.title, required this.browse, required this.create, this.start, this.floor});

  final String title;
  final BrowseFolders browse;
  final CreateFolder create;
  final String? start;
  final String? floor;

  @override
  State<_FolderSheet> createState() => _FolderSheetState();
}

class _FolderSheetState extends State<_FolderSheet> {
  FolderListing? _listing;
  Object? _error;
  bool _loading = true;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _openStart();
  }

  /// The folder in the field if the server shows it, else the folder the picker may not leave, else the allowed folders.
  Future<void> _openStart() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final tries = <String?>[
      if (widget.start != null && widget.start!.isNotEmpty) widget.start,
      if (widget.floor != null && widget.floor != widget.start) widget.floor,
      null,
    ];
    Object? last;
    for (final path in tries) {
      try {
        final listing = await widget.browse(path);
        if (!mounted) return;
        setState(() {
          _listing = listing;
          _error = null;
          _loading = false;
        });
        return;
      } catch (e) {
        last = e;
      }
    }
    if (!mounted) return;
    setState(() {
      _error = last;
      _loading = false;
    });
  }

  Future<void> _open(String? path) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final listing = await widget.browse(path);
      if (!mounted) return;
      setState(() {
        _listing = listing;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  bool get _atFloor {
    final l = _listing;
    final f = widget.floor;
    return l != null && f != null && _trimSlash(l.path) == _trimSlash(f);
  }

  bool get _canGoUp {
    final l = _listing;
    return l != null && !l.top && l.parent != null && !_atFloor && !_loading;
  }

  Future<void> _newFolder() async {
    final l = _listing;
    if (l == null || l.top || _creating) return;
    final name = await showDialog<String>(context: context, builder: (_) => _NameDialog(parent: l.path));
    if (name == null || name.trim().isEmpty || !mounted) return;
    setState(() => _creating = true);
    try {
      final made = await widget.create(l.path, name.trim());
      if (!mounted) return;
      setState(() {
        _listing = made;
        _creating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      Toaster.error(describeServiceError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = _listing;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
          child: Row(
            children: [
              Expanded(child: Text(widget.title, style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 17, fontWeight: FontWeight.w800))),
              IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            l == null
                ? 'These are folders on the server, not on this device.'
                : (l.top ? 'Choose where to start. These are folders on the server.' : l.path),
            style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              TextButton.icon(
                onPressed: _canGoUp ? () => _open((_listing!.parent ?? '').isEmpty ? null : _listing!.parent) : null,
                icon: const Icon(Icons.arrow_upward, size: 18),
                label: const Text('Up'),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: (l != null && !l.top && l.canCreate && !_creating && !_loading) ? _newFolder : null,
                icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                label: const Text('New folder'),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: p.outline),
        Flexible(child: _body(p)),
        Divider(height: 1, color: p.outline),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (l != null && !l.top && l.exists && !l.writable)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('The service cannot write into this folder.', style: TextStyle(color: p.warning, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
              if (l != null && !l.top && !l.exists)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('This folder does not exist yet. It is created when you save.', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                ),
              Row(
                children: [
                  Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel'))),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: (l == null || l.top || _loading) ? null : () => Navigator.of(context).pop(l.path),
                      child: const Text('Use this folder'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _body(GarbigoPalette p) {
    if (_loading && _listing == null) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator()));
    }
    if (_error != null && _listing == null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('The folders could not be loaded. ${describeServiceError(_error!)}', style: TextStyle(color: p.danger, height: 1.4)),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: _openStart, child: const Text('Try again')),
          ],
        ),
      );
    }
    final l = _listing!;
    return Stack(
      children: [
        ListView(
          shrinkWrap: true,
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Text(describeServiceError(_error!), style: TextStyle(color: p.danger, height: 1.4)),
              ),
            if (l.folders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                child: Text(
                  l.top ? 'The server has no folders set for this.' : 'No folders here. Use New folder to add one, or use this folder.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted, height: 1.45),
                ),
              ),
            for (final f in l.folders)
              ListTile(
                leading: Icon(l.top ? Icons.dns_outlined : Icons.folder, color: p.primary),
                title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600)),
                trailing: Icon(Icons.chevron_right, color: p.textMuted),
                onTap: _loading ? null : () => _open(f.path),
              ),
            if (l.truncated)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                child: Text('Only the first folders are shown. Type the path if the one you want is missing.', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
              ),
          ],
        ),
        if (_loading) const Positioned(left: 0, right: 0, top: 0, child: LinearProgressIndicator(minHeight: 2)),
      ],
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.parent});

  final String parent;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _name.text.trim();
    if (v.isEmpty) return;
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New folder'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('It is made inside ${widget.parent}.', style: TextStyle(color: context.palette.textMuted, fontSize: 13, height: 1.4)),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            autofocus: true,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(labelText: 'Folder name'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        ElevatedButton(onPressed: _submit, child: const Text('Create')),
      ],
    );
  }
}
