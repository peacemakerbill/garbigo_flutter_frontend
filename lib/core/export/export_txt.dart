import 'dart:convert';
import 'dart:typed_data';

import 'export_models.dart';
import 'export_support.dart';

/// Plain text that opens anywhere. A table that fits on a line is laid out in aligned columns. A wide table is written as
/// one short block per row, which stays readable on any screen.
Uint8List buildTxt(ExportTable table, ExportOptions options) {
  final shaped = shapeTable(table, options);
  final b = StringBuffer();
  final brand = options.branding;

  void line([String text = '']) => b.writeln(text);
  String rule(int n, [String ch = '=']) => List<String>.filled(n, ch).join();

  final names = <String>[
    if (brand.organization.trim().isNotEmpty) brand.organization.trim(),
    if (brand.tagline.trim().isNotEmpty) brand.tagline.trim(),
    if (brand.contact.trim().isNotEmpty) brand.contact.trim(),
  ];
  for (final name in names) {
    line(name);
  }
  if (names.isNotEmpty) line();

  line(table.title.toUpperCase());
  line(rule(table.title.length.clamp(8, 72)));
  final subtitle = table.subtitle;
  if (subtitle != null && subtitle.trim().isNotEmpty) line(subtitle.trim());
  if (brand.showDate) line('Made ${exportDateTime(DateTime.now())}');
  if (brand.preparedBy.trim().isNotEmpty) line('Prepared by ${brand.preparedBy.trim()}');
  line();

  if (options.showSummary && table.summary.isNotEmpty) {
    final width = table.summary.fold<int>(0, (m, s) => s.label.length > m ? s.label.length : m);
    for (final s in table.summary) {
      line('${s.label.padRight(width)}  ${s.value}');
    }
    line();
  }

  final columns = shaped.columns;
  final rows = shaped.rows;
  final totals = shaped.totals;

  const maxCell = 38;
  String clip(String s) {
    final flat = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length <= maxCell ? flat : '${flat.substring(0, maxCell - 1)}~';
  }

  final widths = <int>[
    for (var c = 0; c < columns.length; c++)
      () {
        var w = columns[c].label.length;
        for (final row in rows) {
          if (c < row.length) {
            final len = clip(row[c].text).length;
            if (len > w) w = len;
          }
        }
        if (totals != null && c < totals.length) {
          final len = clip(totals[c].text).length;
          if (len > w) w = len;
        }
        return w > maxCell ? maxCell : w;
      }(),
  ];
  final lineWidth = widths.fold<int>(0, (a, w) => a + w) + (widths.length > 1 ? (widths.length - 1) * 3 : 0);

  String pad(String text, int width, ExportAlign align) {
    final t = clip(text);
    return align == ExportAlign.right ? t.padLeft(width) : t.padRight(width);
  }

  if (columns.isEmpty) {
    line('Nothing to show.');
  } else if (lineWidth <= 118) {
    line([for (var c = 0; c < columns.length; c++) pad(columns[c].label, widths[c], columns[c].align)].join(' | '));
    line(rule(lineWidth, '-'));
    for (final row in rows) {
      line([
        for (var c = 0; c < columns.length; c++)
          pad(c < row.length ? row[c].text : '', widths[c], columns[c].align),
      ].join(' | ').trimRight());
    }
    if (totals != null) {
      line(rule(lineWidth, '-'));
      line([
        for (var c = 0; c < columns.length; c++)
          pad(c < totals.length ? totals[c].text : '', widths[c], columns[c].align),
      ].join(' | ').trimRight());
    }
  } else {
    final labelWidth = columns.fold<int>(0, (m, c) => c.label.length > m ? c.label.length : m);
    var n = 0;
    for (final row in rows) {
      n++;
      line('Row $n');
      for (var c = 0; c < columns.length; c++) {
        final text = c < row.length ? row[c].text.replaceAll(RegExp(r'\s+'), ' ').trim() : '';
        if (text.isEmpty) continue;
        line('  ${columns[c].label.padRight(labelWidth)}  $text');
      }
      line();
    }
    if (totals != null) {
      line('Totals');
      for (var c = 0; c < columns.length; c++) {
        final text = c < totals.length ? totals[c].text.trim() : '';
        if (text.isEmpty) continue;
        line('  ${columns[c].label.padRight(labelWidth)}  $text');
      }
    }
  }

  line();
  line('${rows.length} ${rows.length == 1 ? 'row' : 'rows'}');
  final notes = table.notes;
  if (notes != null && notes.trim().isNotEmpty) {
    line();
    line(notes.trim());
  }
  if (brand.footer.trim().isNotEmpty) {
    line();
    line(brand.footer.trim());
  }
  line();
  line('Made with ${options.generatedBy}');
  return Uint8List.fromList(<int>[0xEF, 0xBB, 0xBF, ...utf8.encode(b.toString())]);
}
