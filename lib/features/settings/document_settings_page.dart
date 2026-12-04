import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/export/export_models.dart';
import 'package:garbigo_frontend/core/export/export_prefs.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// What a document looks like before anyone chooses anything: the file type, paper, the name and contact line at the top
/// and the footer. The export window starts from these, and each export can still change them.
class DocumentSettingsPage extends StatefulWidget {
  const DocumentSettingsPage({super.key});

  @override
  State<DocumentSettingsPage> createState() => _DocumentSettingsPageState();
}

class _DocumentSettingsPageState extends State<DocumentSettingsPage> {
  ExportPrefs? _prefs;
  final Map<String, TextEditingController> _text = {};
  bool _saving = false;

  static const List<(String, String)> _fields = [
    ('organization', 'Organisation name'),
    ('tagline', 'Line under the name'),
    ('contact', 'Contact line'),
    ('preparedBy', 'Prepared by'),
    ('footer', 'Footer text'),
    ('watermark', 'Watermark'),
  ];

  @override
  void initState() {
    super.initState();
    ExportPrefs.load().then((loaded) {
      if (!mounted) return;
      setState(() {
        _prefs = loaded;
        _text['organization'] = TextEditingController(text: loaded.organization);
        _text['tagline'] = TextEditingController(text: loaded.tagline);
        _text['contact'] = TextEditingController(text: loaded.contact);
        _text['preparedBy'] = TextEditingController(text: loaded.preparedBy);
        _text['footer'] = TextEditingController(text: loaded.footer);
        _text['watermark'] = TextEditingController(text: loaded.watermark);
      });
    });
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final prefs = _prefs;
    if (prefs == null) return;
    setState(() => _saving = true);
    prefs
      ..organization = _text['organization']!.text.trim()
      ..tagline = _text['tagline']!.text.trim()
      ..contact = _text['contact']!.text.trim()
      ..preparedBy = _text['preparedBy']!.text.trim()
      ..footer = _text['footer']!.text.trim()
      ..watermark = _text['watermark']!.text.trim();
    await prefs.save();
    if (!mounted) return;
    setState(() => _saving = false);
    Toaster.success('Document settings saved. New exports start from these.');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final prefs = _prefs;
    if (prefs == null) return const LoadingPane();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        Panel(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('Default file'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final format in ExportFormat.values)
                    ChoiceChip(
                      label: Text(format.label),
                      selected: prefs.format == format,
                      onSelected: (_) => setState(() => prefs.format = format),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(prefs.format.hint, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
              const SizedBox(height: 18),
              const SectionLabel('Paper'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final paper in ExportPaper.values)
                    ChoiceChip(
                      label: Text(paper.label),
                      selected: prefs.paper == paper,
                      onSelected: (_) => setState(() => prefs.paper = paper),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Panel(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('On every document'),
              const SizedBox(height: 10),
              for (final f in _fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(controller: _text[f.$1], decoration: InputDecoration(labelText: f.$2)),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show a summary above the table'),
                value: prefs.showSummary,
                onChanged: (v) => setState(() => prefs.showSummary = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Add totals where numbers can be added up'),
                value: prefs.showTotals,
                onChanged: (v) => setState(() => prefs.showTotals = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Number the rows'),
                value: prefs.rowNumbers,
                onChanged: (v) => setState(() => prefs.rowNumbers = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Print the date'),
                value: prefs.showDate,
                onChanged: (v) => setState(() => prefs.showDate = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Page numbers'),
                value: prefs.pageNumbers,
                onChanged: (v) => setState(() => prefs.pageNumbers = v),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
