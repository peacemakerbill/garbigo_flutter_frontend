import 'export_models.dart';

// Small helpers shared by the builders.

/// The table's columns with a share of the width for each, from the width of what they hold.
List<double> columnWeights(ExportTable table, {bool rowNumbers = false}) {
  final weights = <double>[];
  for (var c = 0; c < table.columns.length; c++) {
    final given = table.columns[c].weight;
    if (given != null) {
      weights.add(given);
      continue;
    }
    var longest = table.columns[c].label.length;
    var sampled = 0;
    for (final row in table.rows) {
      if (c < row.length) {
        final len = row[c].text.length;
        if (len > longest) longest = len;
      }
      if (++sampled >= 200) break;
    }
    if (table.totals != null && c < table.totals!.length && table.totals![c].text.length > longest) longest = table.totals![c].text.length;
    // A little room beyond the longest text, never so little that a short word breaks, never so much that one wide column
    // squeezes the rest. Long text wraps.
    weights.add((longest + 3).clamp(8, 30).toDouble());
  }
  return weights;
}

/// The columns and rows after the options are applied: the "No." column when asked for.
({List<ExportColumn> columns, List<List<ExportCell>> rows, List<ExportCell>? totals}) shapeTable(ExportTable table, ExportOptions options) {
  var columns = table.columns;
  var rows = table.rows;
  var totals = options.showTotals ? table.totals : null;
  if (options.rowNumbers) {
    columns = <ExportColumn>[const ExportColumn('_no', 'No.', align: ExportAlign.right, weight: 7), ...columns];
    var n = 0;
    rows = <List<ExportCell>>[
      for (final r in rows) <ExportCell>[ExportCell('${++n}', number: n, format: ExportNumberFormat.integer), ...r],
    ];
    if (totals != null) totals = <ExportCell>[const ExportCell.empty(), ...totals];
  }
  return (columns: columns, rows: rows, totals: totals);
}

/// "12 Mar 2026".
String exportDate(DateTime d) {
  const months = <String>['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// "12 Mar 2026, 14:05".
String exportDateTime(DateTime d) => '${exportDate(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// The file name, without a folder: the stem, the date, the extension. Letters, digits, dash and underscore only.
String exportFileName(ExportTable table, ExportFormat format, DateTime now) {
  final raw = (table.fileStem ?? table.title).trim();
  final stem = raw.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  final date = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  return '${stem.isEmpty ? 'export' : stem}_$date.${format.extension}';
}

/// Text safe inside XML.
String xmlEscape(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r == 0x26) {
      b.write('&amp;');
    } else if (r == 0x3C) {
      b.write('&lt;');
    } else if (r == 0x3E) {
      b.write('&gt;');
    } else if (r == 0x22) {
      b.write('&quot;');
    } else if (r == 0x27) {
      b.write('&apos;');
    } else if (r == 0x9 || r == 0xA || r == 0xD || (r >= 0x20 && r <= 0xD7FF) || (r >= 0xE000 && r <= 0xFFFD) || (r >= 0x10000 && r <= 0x10FFFF)) {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}
