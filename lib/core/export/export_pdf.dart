import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'export_models.dart';
import 'export_support.dart';
import 'export_themes.dart';
import 'picture_info.dart';

PdfColor _c(int rgb) => PdfColor.fromInt(0xFF000000 | (rgb & 0xFFFFFF));

pw.TextAlign _textAlign(ExportAlign a) => switch (a) { ExportAlign.left => pw.TextAlign.left, ExportAlign.center => pw.TextAlign.center, ExportAlign.right => pw.TextAlign.right };

pw.Alignment _alignment(ExportAlign a) => switch (a) { ExportAlign.left => pw.Alignment.centerLeft, ExportAlign.center => pw.Alignment.center, ExportAlign.right => pw.Alignment.centerRight };

/// A PDF: the logo, the names, the title, the summary and the table in the chosen theme, with a footer and page numbers on
/// every page. The table header repeats on each page.
Future<Uint8List> buildPdf(ExportTable table, ExportOptions options) async {
  final theme = options.theme;
  final b = options.branding;
  final shaped = shapeTable(table, options);
  final columns = shaped.columns;
  final now = DateTime.now();

  final base = PdfPageFormat(options.paper.widthMm * PdfPageFormat.mm, options.paper.heightMm * PdfPageFormat.mm);
  final format = options.landscape ? base.landscape : base;
  const marginSide = 36.0;
  final contentWidth = format.width - marginSide * 2;

  // Fonts. The files given are used, so any language prints. Otherwise the built in fonts, which cover Western Europe.
  pw.Font? file(Uint8List? bytes) => bytes == null ? null : pw.Font.ttf(ByteData.sublistView(bytes));
  final f = options.fonts;
  final pw.Font regular;
  final pw.Font bold;
  switch (theme.font) {
    case ThemeFont.sans:
      regular = file(f.sans) ?? pw.Font.helvetica();
      bold = file(f.sansBold) ?? (f.sans != null ? file(f.sans)! : pw.Font.helveticaBold());
    case ThemeFont.serif:
      regular = file(f.serif) ?? pw.Font.times();
      bold = file(f.serifBold) ?? (f.serif != null ? file(f.serif)! : pw.Font.timesBold());
    case ThemeFont.mono:
      regular = file(f.mono) ?? pw.Font.courier();
      bold = file(f.monoBold) ?? (f.mono != null ? file(f.mono)! : pw.Font.courierBold());
  }
  final fallbacks = <pw.Font>[
    if (f.sans != null) file(f.sans)!,
  ];
  final pdfTheme = pw.ThemeData.withFont(base: regular, bold: bold, italic: regular, boldItalic: bold, fontFallback: fallbacks);

  final ink = _c(theme.ink);
  final muted = _c(theme.muted);
  final accent = _c(theme.accent);
  final rule = _c(theme.rule);
  final tint = _c(theme.tint);
  final onAccent = _c(theme.onAccent);

  pw.TextStyle style({double size = 9, bool isBold = false, PdfColor? color}) => pw.TextStyle(fontSize: size, color: color ?? ink, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal);

  pw.MemoryImage? imageOf(Uint8List? bytes) {
    if (bytes == null || readPictureInfo(bytes) == null) return null;
    try {
      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }

  final logo = imageOf(b.logo);
  final logoInfo = b.logo == null ? null : readPictureInfo(b.logo!);
  final banner = imageOf(b.banner);
  final bannerInfo = b.banner == null ? null : readPictureInfo(b.banner!);

  final centered = theme.layout == HeaderLayout.centered;
  final crossAlign = centered ? pw.CrossAxisAlignment.center : pw.CrossAxisAlignment.start;

  final namesColumn = <pw.Widget>[
    if (b.organization.trim().isNotEmpty) pw.Text(b.organization.trim(), style: style(size: 12.5, isBold: true)),
    if (b.tagline.trim().isNotEmpty) pw.Text(b.tagline.trim(), style: style(size: 9, color: muted)),
    if (b.contact.trim().isNotEmpty) pw.Text(b.contact.trim(), style: style(size: 8.5, color: muted)),
  ];

  final head = <pw.Widget>[];
  if (banner != null && bannerInfo != null) {
    final height = (contentWidth / bannerInfo.aspect).clamp(30.0, 90.0).toDouble();
    head.add(pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.ClipRect(child: pw.SizedBox(width: contentWidth, height: height, child: pw.Image(banner, fit: pw.BoxFit.cover))),
    ));
  }
  if (logo != null && logoInfo != null) {
    final (w, h) = logoInfo.fit(150, 52);
    final logoWidget = pw.SizedBox(width: w, height: h, child: pw.Image(logo, fit: pw.BoxFit.contain));
    if (centered) {
      head.add(pw.Center(child: logoWidget));
      head.add(pw.SizedBox(height: 6));
    } else if (namesColumn.isNotEmpty) {
      head.add(pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          logoWidget,
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: List<pw.Widget>.of(namesColumn)),
        ],
      ));
      namesColumn.clear();
    } else {
      head.add(logoWidget);
      head.add(pw.SizedBox(height: 6));
    }
  }
  if (namesColumn.isNotEmpty) {
    head.add(pw.Column(crossAxisAlignment: crossAlign, children: namesColumn));
  }
  if (head.isNotEmpty) head.add(pw.SizedBox(height: 12));

  // Title.
  switch (theme.layout) {
    case HeaderLayout.band:
      head.add(pw.Container(
        width: contentWidth,
        color: accent,
        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: pw.Text(table.title, style: style(size: 19, isBold: true, color: onAccent)),
      ));
    case HeaderLayout.centered:
      head.add(pw.Container(
        width: contentWidth,
        padding: const pw.EdgeInsets.only(bottom: 6),
        decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: ink, width: 1.2))),
        child: pw.Center(child: pw.Text(table.title, style: style(size: 20, isBold: true))),
      ));
    case HeaderLayout.plain:
      head.add(pw.Container(
        width: contentWidth,
        padding: const pw.EdgeInsets.only(bottom: 6),
        decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: accent, width: 2.2))),
        child: pw.Text(table.title, style: style(size: 20, isBold: true, color: accent)),
      ));
  }
  final sub = <String>[
    if ((table.subtitle ?? '').trim().isNotEmpty) table.subtitle!.trim(),
    if (b.showDate) 'Generated ${exportDate(now)}',
    if (b.preparedBy.trim().isNotEmpty) 'Prepared by ${b.preparedBy.trim()}',
  ];
  if (sub.isNotEmpty) {
    head.add(pw.Padding(
      padding: const pw.EdgeInsets.only(top: 6),
      child: pw.SizedBox(width: contentWidth, child: pw.Text(sub.join('     |     '), textAlign: centered ? pw.TextAlign.center : pw.TextAlign.left, style: style(size: 8.5, color: muted))),
    ));
  }
  head.add(pw.SizedBox(height: 14));

  // Summary.
  final summary = <pw.Widget>[];
  if (options.showSummary && table.summary.isNotEmpty) {
    summary.add(pw.Container(
      width: contentWidth,
      color: tint,
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: pw.Column(
        children: <pw.Widget>[
          for (final s in table.summary)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2.2),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: <pw.Widget>[
                  pw.Text(s.label, style: style(size: 9.5, isBold: s.emphasis, color: s.emphasis ? ink : muted)),
                  pw.Text(s.value, style: style(size: 9.5, isBold: true)),
                ],
              ),
            ),
        ],
      ),
    ));
    summary.add(pw.SizedBox(height: 16));
  }

  // Table.
  final weights = columnWeights(table.copyWith(columns: columns, rows: shaped.rows, totals: shaped.totals));
  final widths = <int, pw.TableColumnWidth>{for (var i = 0; i < weights.length; i++) i: pw.FlexColumnWidth(weights[i])};

  pw.Widget cell(String text, ExportAlign a, {bool isBold = false, PdfColor? color, double size = 8.8}) {
    return pw.Container(
      alignment: _alignment(a),
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
      child: pw.Text(text, textAlign: _textAlign(a), style: style(size: size, isBold: isBold, color: color)),
    );
  }

  final filledHeader = theme.look != TableLook.ruled;
  final headerRow = pw.TableRow(
    repeat: true,
    decoration: pw.BoxDecoration(
      color: filledHeader ? accent : null,
      border: filledHeader ? null : pw.Border(bottom: pw.BorderSide(color: accent, width: 1.4)),
    ),
    children: <pw.Widget>[
      for (final c in columns) cell(c.label, c.align, isBold: true, color: filledHeader ? onAccent : accent),
    ],
  );
  final dataRows = <pw.TableRow>[];
  var stripe = false;
  for (final row in shaped.rows) {
    dataRows.add(pw.TableRow(
      decoration: (theme.zebra && stripe) ? pw.BoxDecoration(color: tint) : null,
      children: <pw.Widget>[
        for (var i = 0; i < columns.length; i++) cell(i < row.length ? row[i].text : '', columns[i].align),
      ],
    ));
    stripe = !stripe;
  }
  final totals = shaped.totals;
  if (totals != null) {
    dataRows.add(pw.TableRow(
      decoration: pw.BoxDecoration(color: tint, border: pw.Border(top: pw.BorderSide(color: ink, width: 1.2))),
      children: <pw.Widget>[
        for (var i = 0; i < columns.length; i++) cell(i < totals.length ? totals[i].text : '', columns[i].align, isBold: true),
      ],
    ));
  }
  final tableBorder = switch (theme.look) {
    TableLook.grid => pw.TableBorder.all(color: rule, width: 0.6),
    TableLook.filled => pw.TableBorder(bottom: pw.BorderSide(color: rule, width: 0.6), horizontalInside: pw.BorderSide(color: rule, width: 0.5)),
    TableLook.ruled => pw.TableBorder(bottom: pw.BorderSide(color: accent, width: 0.8), horizontalInside: pw.BorderSide(color: rule, width: 0.4)),
  };

  final doc = pw.Document(
    title: table.title,
    author: b.preparedBy.trim().isNotEmpty ? b.preparedBy.trim() : (b.organization.trim().isNotEmpty ? b.organization.trim() : options.generatedBy),
    creator: options.generatedBy,
  );

  final footerLeft = b.footer.trim().isNotEmpty ? b.footer.trim() : (options.generatedBy.trim().isNotEmpty ? 'Generated by ${options.generatedBy.trim()}' : '');
  final watermark = b.watermark.trim();

  doc.addPage(pw.MultiPage(
    pageTheme: pw.PageTheme(
      pageFormat: format,
      theme: pdfTheme,
      margin: const pw.EdgeInsets.fromLTRB(marginSide, 36, marginSide, 42),
      buildBackground: watermark.isEmpty
          ? null
          : (context) => pw.FullPage(
                ignoreMargins: true,
                child: pw.Center(
                  child: pw.Transform.rotate(
                    angle: 0.6,
                    child: pw.Opacity(opacity: 0.07, child: pw.Text(watermark, style: style(size: 80, isBold: true, color: accent))),
                  ),
                ),
              ),
    ),
    footer: (context) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 5),
      decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: rule, width: 0.6))),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(footerLeft, style: style(size: 8, color: muted)),
          if (b.pageNumbers) pw.Text('Page ${context.pageNumber} of ${context.pagesCount}', style: style(size: 8, color: muted)),
        ],
      ),
    ),
    build: (context) => <pw.Widget>[
      ...head,
      ...summary,
      if (shaped.rows.isEmpty)
        pw.Padding(padding: const pw.EdgeInsets.only(top: 8), child: pw.Text('Nothing to list.', style: style(size: 10, color: muted)))
      else
        pw.Table(columnWidths: widths, border: tableBorder, children: <pw.TableRow>[headerRow, ...dataRows]),
      if ((table.notes ?? '').trim().isNotEmpty)
        pw.Padding(padding: const pw.EdgeInsets.only(top: 12), child: pw.Text(table.notes!.trim(), style: style(size: 8.5, color: muted))),
    ],
  ));

  return Uint8List.fromList(await doc.save());
}
