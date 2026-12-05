import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/export/export_assets.dart';
import 'package:garbigo_frontend/core/export/export_engine.dart';
import 'package:garbigo_frontend/core/export/export_models.dart';
import 'package:garbigo_frontend/core/export/export_prefs.dart';
import 'package:garbigo_frontend/core/export/export_theme_preview.dart';
import 'package:garbigo_frontend/core/export/export_themes.dart';
import 'package:garbigo_frontend/core/files/pick_files.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/applications/file_save.dart';

/// Opens the export window for [table]. The person picks the kind of file and how it should look, and the choices are kept
/// on this device for next time.
Future<void> showExportDialog(BuildContext context, ExportTable table) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: context.palette.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.palette.radius + 4)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 820),
        child: _ExportBody(table: table),
      ),
    ),
  );
}

/// A button that opens the export window. [tableBuilder] runs when it is pressed, so the file reflects what is on screen
/// at that moment, including any search or filter.
class ExportButton extends StatelessWidget {
  const ExportButton({super.key, required this.tableBuilder, this.label = 'Export', this.compact = false});

  final ExportTable Function() tableBuilder;
  final String label;

  /// An icon with no words, for tight places.
  final bool compact;

  void _open(BuildContext context) {
    final ExportTable table;
    try {
      table = tableBuilder();
    } catch (_) {
      Toaster.error('There is nothing to export yet.');
      return;
    }
    if (table.rows.isEmpty) {
      Toaster.warning('There are no rows to export. Change the search or filters and try again.');
      return;
    }
    showExportDialog(context, table);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (compact) {
      return IconButton(
        tooltip: label,
        onPressed: () => _open(context),
        icon: Icon(Icons.file_download_outlined, color: p.textStrong),
      );
    }
    return OutlinedButton.icon(
      onPressed: () => _open(context),
      icon: const Icon(Icons.file_download_outlined, size: 19),
      label: Text(label),
      style: OutlinedButton.styleFrom(foregroundColor: p.textStrong, side: BorderSide(color: p.outline)),
    );
  }
}

/// Builds an [ExportTable] from rows of plain values, for screens that hold maps.
ExportTable exportTableFromMaps({
  required String title,
  String? subtitle,
  required List<Map<String, dynamic>> rows,
  required List<ExportField> fields,
  List<ExportSummaryLine> summary = const <ExportSummaryLine>[],
  String? fileStem,
}) {
  return ExportTable(
    title: title,
    subtitle: subtitle,
    fileStem: fileStem,
    summary: summary,
    columns: <ExportColumn>[
      for (final f in fields) ExportColumn(f.label, f.label, align: f.numeric ? ExportAlign.right : ExportAlign.left),
    ],
    rows: <List<ExportCell>>[
      for (final row in rows)
        <ExportCell>[
          for (final f in fields) f.cell(row),
        ],
    ],
  );
}

/// One column of an export built from maps.
class ExportField {
  const ExportField(this.label, this.read, {this.numeric = false});

  final String label;
  final dynamic Function(Map<String, dynamic> row) read;
  final bool numeric;

  ExportCell cell(Map<String, dynamic> row) {
    final value = read(row);
    if (value == null) return const ExportCell.empty();
    if (numeric && value is num) {
      return ExportCell(
        value is int ? '$value' : value.toStringAsFixed(2),
        number: value,
        format: value is int ? ExportNumberFormat.integer : ExportNumberFormat.decimal,
      );
    }
    return ExportCell(value.toString());
  }
}

class _Job {
  const _Job(this.table, this.options);

  final ExportTable table;
  final ExportOptions options;
}

Future<ExportFile> _runJob(_Job job) => buildExport(job.table, job.options);

class _ExportBody extends StatefulWidget {
  const _ExportBody({required this.table});

  final ExportTable table;

  @override
  State<_ExportBody> createState() => _ExportBodyState();
}

class _ExportBodyState extends State<_ExportBody> {
  ExportPrefs? _p;
  late Set<int> _selected;
  late bool _landscape;
  bool _busy = false;
  String? _savedName;
  ExportFile? _built;
  final TextEditingController _fileName = TextEditingController();
  final TextEditingController _organization = TextEditingController();
  final TextEditingController _tagline = TextEditingController();
  final TextEditingController _contact = TextEditingController();
  final TextEditingController _footer = TextEditingController();
  final TextEditingController _preparedBy = TextEditingController();
  final TextEditingController _watermark = TextEditingController();

  ExportTable get _table => widget.table;

  @override
  void initState() {
    super.initState();
    final n = _table.columns.length;
    _selected = <int>{for (var i = 0; i < (n > 10 ? 10 : n); i++) i};
    _landscape = n > 6;
    _load();
  }

  Future<void> _load() async {
    final p = await ExportPrefs.load();
    if (!mounted) return;
    _organization.text = p.organization.isEmpty ? 'Garbigo' : p.organization;
    _tagline.text = p.tagline;
    _contact.text = p.contact;
    _footer.text = p.footer;
    _preparedBy.text = p.preparedBy;
    _watermark.text = p.watermark;
    setState(() => _p = p);
  }

  @override
  void dispose() {
    _fileName.dispose();
    _organization.dispose();
    _tagline.dispose();
    _contact.dispose();
    _footer.dispose();
    _preparedBy.dispose();
    _watermark.dispose();
    super.dispose();
  }

  ExportTable _chosenTable() {
    final picked = _selected.toList()..sort();
    if (picked.length == _table.columns.length) return _table;
    final totals = _table.totals;
    return _table.copyWith(
      columns: <ExportColumn>[for (final i in picked) _table.columns[i]],
      rows: <List<ExportCell>>[
        for (final row in _table.rows)
          <ExportCell>[for (final i in picked) i < row.length ? row[i] : const ExportCell.empty()],
      ],
      totals: totals == null
          ? null
          : <ExportCell>[for (final i in picked) i < totals.length ? totals[i] : const ExportCell.empty()],
      dropTotals: totals == null,
    );
  }

  String _nameFor(ExportFile file) {
    final typed = _fileName.text.trim();
    if (typed.isEmpty) return file.name;
    final clean = typed.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_');
    final ext = file.name.contains('.') ? file.name.substring(file.name.lastIndexOf('.')) : '';
    return ext.isEmpty || clean.toLowerCase().endsWith(ext.toLowerCase()) ? clean : '$clean$ext';
  }

  Future<void> _export() async {
    final p = _p;
    if (p == null || _busy) return;
    if (_selected.isEmpty) {
      Toaster.warning('Choose at least one column to export.');
      return;
    }
    setState(() => _busy = true);
    p.organization = _organization.text.trim();
    p.tagline = _tagline.text.trim();
    p.contact = _contact.text.trim();
    p.footer = _footer.text.trim();
    p.preparedBy = _preparedBy.text.trim();
    p.watermark = _watermark.text.trim();
    try {
      final options = ExportOptions(
        format: p.format,
        theme: exportThemeById(p.themeId).withAccent(p.accent),
        branding: ExportBranding(
          organization: p.organization,
          tagline: p.tagline,
          contact: p.contact,
          footer: p.footer,
          preparedBy: p.preparedBy,
          watermark: p.watermark,
          logo: p.logo == ExportLogoChoice.custom ? p.customLogo : null,
          banner: p.banner,
          showDate: p.showDate,
          pageNumbers: p.pageNumbers,
        ),
        landscape: _landscape,
        paper: p.paper,
        showSummary: p.showSummary,
        showTotals: p.showTotals,
        rowNumbers: p.rowNumbers,
        fonts: p.format == ExportFormat.pdf ? await loadExportFonts() : const ExportFonts(),
      );
      final job = _Job(_chosenTable(), options);
      ExportFile file;
      try {
        file = await compute(_runJob, job);
      } catch (_) {
        file = await buildExport(job.table, job.options);
      }
      _built = file;
      await _saveBuilt();
      await p.save();
    } catch (e) {
      Toaster.error('Could not make the file. $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveBuilt() async {
    final file = _built;
    if (file == null) return;
    final name = _nameFor(file);
    try {
      final saved = await saveBytesAs(name, file.bytes);
      if (!mounted) return;
      if (saved) {
        setState(() => _savedName = name);
        Toaster.success('$name is saved.');
      } else {
        Toaster.info('Nothing was saved. Press Save to choose where to put it.');
      }
    } catch (e) {
      Toaster.error('Could not save the file. $e');
    }
  }

  Future<Uint8List?> _pickPicture(int maxSide) async {
    final result = await pickFilesAnywhere(type: FileType.image, withData: true);
    final bytes = result?.files.single.bytes;
    if (bytes == null) return null;
    final png = await preparePicture(bytes, maxSide: maxSide);
    if (png == null) Toaster.error('That file is not a picture the app can read.');
    return png;
  }

  Future<void> _pickLogo() async {
    final p = _p;
    if (p == null) return;
    final png = await _pickPicture(700);
    if (png == null || !mounted) return;
    setState(() {
      p.customLogo = png;
      p.logo = ExportLogoChoice.custom;
    });
  }

  Future<void> _pickBanner() async {
    final p = _p;
    if (p == null) return;
    final png = await _pickPicture(1600);
    if (png == null || !mounted) return;
    setState(() => p.banner = png);
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.palette;
    final p = _p;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 10, 6),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: pal.primarySoft, borderRadius: BorderRadius.circular(pal.radius)),
                child: Icon(Icons.file_download_outlined, color: pal.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Export',
                      style: TextStyle(fontFamily: pal.displayFont, fontWeight: FontWeight.w700, fontSize: 20, color: pal.textStrong),
                    ),
                    Text(
                      '${_table.title}, ${_table.rows.length} ${_table.rows.length == 1 ? 'row' : 'rows'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: pal.textMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: pal.textMuted),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: pal.outline),
        Flexible(
          child: p == null
              ? const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 8),
                  child: _content(context, p),
                ),
        ),
        if (p != null) ...[
          Divider(height: 1, color: pal.outline),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _fileName,
                  decoration: const InputDecoration(
                    labelText: 'File name',
                    hintText: 'Leave empty to use the suggested name',
                    prefixIcon: Icon(Icons.drive_file_rename_outline),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (_savedName != null)
                      Expanded(
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_outline, color: pal.success, size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _savedName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: pal.textMuted, fontSize: 12.5),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const Spacer(),
                    if (_built != null && !_busy)
                      TextButton.icon(
                        onPressed: _saveBuilt,
                        icon: const Icon(Icons.save_alt, size: 18),
                        label: const Text('Save again'),
                      ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _busy ? null : _export,
                      style: FilledButton.styleFrom(backgroundColor: pal.primary, foregroundColor: pal.onPrimary),
                      icon: _busy
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.file_download_outlined, size: 19),
                      label: Text(_busy ? 'Making the file' : 'Export as ${p.format.label}'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _content(BuildContext context, ExportPrefs p) {
    final pal = context.palette;
    final plain = p.format == ExportFormat.csv;
    final text = p.format == ExportFormat.txt;
    final isPdf = p.format == ExportFormat.pdf;
    final hasSummary = _table.summary.isNotEmpty;
    final hasTotals = _table.totals != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Label('File type'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final f in ExportFormat.values)
              _FormatTile(format: f, selected: p.format == f, onTap: () => setState(() => p.format = f)),
          ],
        ),
        if (plain || text)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              plain
                  ? 'A CSV file holds the table only, the column names and the rows. It has no look, logo or summary, so other programs can read it.'
                  : 'A text file is plain words with the table laid out in columns. It has no colours, but the name, date and footer below are added.',
              style: TextStyle(fontSize: 12.5, height: 1.4, color: pal.textMuted),
            ),
          ),
        if (!plain && !text) ...[
          const SizedBox(height: 18),
          _Section(
            title: 'Look',
            initiallyExpanded: true,
            children: [
              SizedBox(
                height: 168,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final t in exportThemes)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _ThemeCard(
                          theme: t.withAccent(p.themeId == t.id ? p.accent : null),
                          selected: p.themeId == t.id,
                          logo: p.logo != ExportLogoChoice.none,
                          onTap: () => setState(() => p.themeId = t.id),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const _Label('Colour'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _Swatch(
                    color: Color(0xFF000000 | exportThemeById(p.themeId).accent),
                    selected: p.accent == null,
                    label: 'Theme colour',
                    auto: true,
                    onTap: () => setState(() => p.accent = null),
                  ),
                  for (final c in exportAccents)
                    _Swatch(
                      color: Color(0xFF000000 | c),
                      selected: p.accent == c,
                      label: '#${hexOf(c)}',
                      onTap: () => setState(() => p.accent = c),
                    ),
                ],
              ),
            ],
          ),
        ],
        if (!plain)
          _Section(
            title: 'Names and logo',
            initiallyExpanded: text,
            children: [
              if (!text) ...[
                const _Label('Logo'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('No logo'),
                      selected: p.logo == ExportLogoChoice.none,
                      onSelected: (_) => setState(() => p.logo = ExportLogoChoice.none),
                    ),
                    ChoiceChip(
                      label: const Text('My logo'),
                      selected: p.logo == ExportLogoChoice.custom,
                      onSelected: (_) {
                        if (p.customLogo == null) {
                          _pickLogo();
                        } else {
                          setState(() => p.logo = ExportLogoChoice.custom);
                        }
                      },
                    ),
                  ],
                ),
                if (p.customLogo != null && p.logo == ExportLogoChoice.custom)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      children: [
                        Container(
                          height: 48,
                          constraints: const BoxConstraints(maxWidth: 140),
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            border: Border.all(color: pal.outline),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Image.memory(p.customLogo!, fit: BoxFit.contain),
                        ),
                        const SizedBox(width: 10),
                        TextButton(onPressed: _pickLogo, child: const Text('Change')),
                        TextButton(
                          onPressed: () => setState(() {
                            p.customLogo = null;
                            p.logo = ExportLogoChoice.none;
                          }),
                          child: const Text('Remove'),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                const _Label('Banner picture'),
                if (p.banner == null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _pickBanner,
                      icon: const Icon(Icons.add_photo_alternate_outlined, size: 19),
                      label: const Text('Add a banner'),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(height: 54, child: Image.memory(p.banner!, fit: BoxFit.cover)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      TextButton(onPressed: _pickBanner, child: const Text('Change')),
                      TextButton(onPressed: () => setState(() => p.banner = null), child: const Text('Remove')),
                    ],
                  ),
                const SizedBox(height: 14),
              ],
              _field('Your name or company', _organization),
              _field('Tagline', _tagline),
              _field('Address, phone or website', _contact),
              _field('Prepared by', _preparedBy),
              _field('Footer on every page', _footer),
              if (isPdf) _field('Watermark across each page', _watermark, hint: 'For example CONFIDENTIAL'),
              _toggle('Show the date made', p.showDate, (v) => setState(() => p.showDate = v)),
              if (!text) _toggle('Number the pages', p.pageNumbers, (v) => setState(() => p.pageNumbers = v)),
            ],
          ),
        if (!plain && !text)
          _Section(
            title: 'Page and content',
            children: [
              const _Label('Paper'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final x in ExportPaper.values)
                    ChoiceChip(label: Text(x.label), selected: p.paper == x, onSelected: (_) => setState(() => p.paper = x)),
                  ChoiceChip(label: const Text('Upright'), selected: !_landscape, onSelected: (_) => setState(() => _landscape = false)),
                  ChoiceChip(label: const Text('Sideways'), selected: _landscape, onSelected: (_) => setState(() => _landscape = true)),
                ],
              ),
              const SizedBox(height: 6),
              if (hasSummary) _toggle('Show the summary at the top', p.showSummary, (v) => setState(() => p.showSummary = v)),
              if (hasTotals) _toggle('Show the totals row', p.showTotals, (v) => setState(() => p.showTotals = v)),
              _toggle('Number the rows', p.rowNumbers, (v) => setState(() => p.rowNumbers = v)),
            ],
          ),
        _Section(
          title: 'Columns (${_selected.length} of ${_table.columns.length})',
          children: [
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _selected = <int>{for (var i = 0; i < _table.columns.length; i++) i}),
                  child: const Text('All'),
                ),
                TextButton(onPressed: () => setState(() => _selected = <int>{}), child: const Text('None')),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (var i = 0; i < _table.columns.length; i++)
                  FilterChip(
                    label: Text(_table.columns[i].label),
                    selected: _selected.contains(i),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _selected.add(i);
                      } else {
                        _selected.remove(i);
                      }
                    }),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _field(String label, TextEditingController controller, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(controller: controller, decoration: InputDecoration(labelText: label, hintText: hint)),
    );
  }

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label, style: const TextStyle(fontSize: 14)),
      value: value,
      onChanged: onChanged,
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: context.palette.textMuted),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.initiallyExpanded = false});

  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        initiallyExpanded: initiallyExpanded,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: context.palette.textStrong)),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        expandedAlignment: Alignment.topLeft,
        children: children,
      ),
    );
  }
}

class _FormatTile extends StatelessWidget {
  const _FormatTile({required this.format, required this.selected, required this.onTap});

  final ExportFormat format;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon {
    switch (format) {
      case ExportFormat.pdf:
        return Icons.picture_as_pdf_outlined;
      case ExportFormat.excel:
        return Icons.table_chart_outlined;
      case ExportFormat.word:
        return Icons.description_outlined;
      case ExportFormat.csv:
        return Icons.grid_on;
      case ExportFormat.txt:
        return Icons.notes;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(p.radius);
    return InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        width: 224,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: radius,
          color: selected ? p.primarySoft : null,
          border: Border.all(color: selected ? p.primary : p.outline, width: selected ? 1.6 : 1),
        ),
        child: Row(
          children: [
            Icon(_icon, size: 26, color: selected ? p.primary : p.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    format.label,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: p.textStrong),
                  ),
                  Text(
                    format.hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, height: 1.3, color: p.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.theme, required this.selected, required this.logo, required this.onTap});

  final ExportTheme theme;
  final bool selected;
  final bool logo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: theme.description,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 112,
          child: Column(
            children: [
              Container(
                width: 112,
                height: 134,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: selected ? p.primary : Colors.transparent, width: 2),
                ),
                child: CustomPaint(
                  painter: ExportThemePreview(theme, logo: logo, paper: Colors.white, outline: p.outline),
                  child: const SizedBox.expand(),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                theme.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: p.textStrong,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.selected, required this.label, required this.onTap, this.auto = false});

  final Color color;
  final bool selected;
  final String label;
  final bool auto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final light = color.computeLuminance() > 0.55;
    return Tooltip(
      message: label,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(color: selected ? p.textStrong : p.outline, width: selected ? 2.4 : 1),
          ),
          child: selected
              ? Icon(Icons.check, size: 18, color: light ? Colors.black : Colors.white)
              : (auto ? Icon(Icons.auto_awesome, size: 15, color: light ? Colors.black54 : Colors.white70) : null),
        ),
      ),
    );
  }
}
