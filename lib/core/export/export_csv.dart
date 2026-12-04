import 'dart:convert';
import 'dart:typed_data';

import 'export_models.dart';
import 'export_support.dart';

/// A CSV that Excel opens correctly: UTF-8 with a byte order mark, commas, quotes where needed, amounts as plain numbers.
/// It holds the table only, the header and the rows, so other programs can read it without cleaning. The summary lines and
/// the totals row are left out.
Uint8List buildCsv(ExportTable table, ExportOptions options) {
  final shaped = shapeTable(table, options);
  final lines = <String>[];
  lines.add(shaped.columns.map((c) => _field(c.label)).join(','));
  for (final row in shaped.rows) {
    lines.add(row.map(_cell).join(','));
  }
  final text = '${lines.join('\r\n')}\r\n';
  return Uint8List.fromList(<int>[0xEF, 0xBB, 0xBF, ...utf8.encode(text)]);
}

final RegExp _numberLike = RegExp(r'^[+-][0-9\s().,-]+$');

String _cell(ExportCell c) {
  final n = c.number;
  if (n != null) {
    if (c.format == ExportNumberFormat.decimal) return n.toDouble().toStringAsFixed(2);
    if (n is int) return '$n';
    final d = n.toDouble();
    return d == d.truncateToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(2);
  }
  return _field(c.text);
}

String _field(String s) {
  var v = s;
  // A cell that starts with = or @, or with a sign that is not part of a number or phone number, would run as a formula
  // in a spreadsheet. A quote in front keeps it as text.
  if (v.isNotEmpty && ('=@'.contains(v[0]) || (('+-'.contains(v[0])) && !_numberLike.hasMatch(v)))) v = "'$v";
  if (v.contains(',') || v.contains('"') || v.contains('\n') || v.contains('\r')) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}
