import 'dart:typed_data';

import 'export_csv.dart';
import 'export_docx.dart';
import 'export_models.dart';
import 'export_pdf.dart';
import 'export_support.dart';
import 'export_txt.dart';
import 'export_xlsx.dart';

/// Turns a table into a file in the chosen format and look.
Future<ExportFile> buildExport(ExportTable table, ExportOptions options) async {
  final Uint8List bytes;
  switch (options.format) {
    case ExportFormat.pdf:
      bytes = await buildPdf(table, options);
    case ExportFormat.excel:
      bytes = buildXlsx(table, options);
    case ExportFormat.word:
      bytes = buildDocx(table, options);
    case ExportFormat.csv:
      bytes = buildCsv(table, options);
    case ExportFormat.txt:
      bytes = buildTxt(table, options);
  }
  return ExportFile(name: exportFileName(table, options.format, DateTime.now()), bytes: bytes, mime: options.format.mime);
}
