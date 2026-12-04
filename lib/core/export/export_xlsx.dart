import 'dart:typed_data';

import 'export_models.dart';
import 'export_support.dart';
import 'export_themes.dart';
import 'picture_info.dart';
import 'zip_writer.dart';

/// An Excel workbook with one sheet: the logo, the names, the title, the summary and the table in the chosen theme. Amounts
/// are real numbers, so the sheet can add them up, and the header row has filters.
Uint8List buildXlsx(ExportTable table, ExportOptions options) {
  final theme = options.theme;
  final shaped = shapeTable(table, options);
  final columns = shaped.columns;
  final n = columns.isEmpty ? 1 : columns.length;
  final styles = _StyleBook(theme);
  final sheet = _SheetBuilder(n);
  final now = DateTime.now();
  final b = options.branding;

  // Column widths, in characters.
  final weights = columnWeights(table.copyWith(columns: columns, rows: shaped.rows, totals: shaped.totals), rowNumbers: false);
  final widths = <double>[for (final w in weights) (w * 1.1 + 2).clamp(8.0, 46.0).toDouble()];
  final totalPx = widths.fold<double>(0, (sum, w) => sum + (w * 7 + 5));

  final pictures = <_Picture>[];
  Uint8List? bannerBytes;
  Uint8List? logoBytes;
  PictureInfo? bannerInfo;
  PictureInfo? logoInfo;
  if (b.banner != null) {
    bannerInfo = readPictureInfo(b.banner!);
    if (bannerInfo != null) bannerBytes = b.banner;
  }
  if (b.logo != null) {
    logoInfo = readPictureInfo(b.logo!);
    if (logoInfo != null) logoBytes = b.logo;
  }

  final align = theme.layout == HeaderLayout.centered ? _H.center : _H.left;

  if (bannerInfo != null) {
    final (w, h) = bannerInfo.fit(totalPx, 110);
    final row = sheet.addRow(height: h * 0.75 + 4);
    pictures.add(_Picture(row - 1, w, h, 'banner', bannerInfo));
  }
  if (logoInfo != null) {
    final (w, h) = logoInfo.fit(190, 64);
    final row = sheet.addRow(height: h * 0.75 + 6);
    pictures.add(_Picture(row - 1, w, h, 'logo', logoInfo));
    if (theme.layout == HeaderLayout.centered) pictures.last.leftPx = (totalPx - w) / 2;
  }
  void nameRow(String text, {bool bold = false, double size = 10, int? color}) {
    if (text.trim().isEmpty) return;
    final style = styles.xf(font: styles.font(size: size, bold: bold, color: color ?? theme.muted), halign: align);
    sheet.addRow(height: size + 6, cells: <_Cell>[_Cell.text(1, text, style)], mergeTo: n);
  }

  nameRow(b.organization.trim(), bold: true, size: 13, color: theme.ink);
  nameRow(b.tagline.trim());
  nameRow(b.contact.trim());
  if (b.hasNames || logoInfo != null || bannerInfo != null) sheet.addRow(height: 6);

  // Title.
  final titleText = table.title;
  if (theme.layout == HeaderLayout.band) {
    final style = styles.xf(font: styles.font(size: 18, bold: true, color: theme.onAccent), fill: styles.fill(theme.accent), halign: _H.left, indent: 1, valign: _V.center);
    final fillStyle = styles.xf(fill: styles.fill(theme.accent));
    sheet.addRow(height: 34, cells: <_Cell>[_Cell.text(1, titleText, style), for (var c = 2; c <= n; c++) _Cell.blank(c, fillStyle)], mergeTo: n);
  } else if (theme.layout == HeaderLayout.centered) {
    final style = styles.xf(font: styles.font(size: 18, bold: true, color: theme.ink), halign: _H.center, valign: _V.center, border: styles.border(bottom: _Line(theme.ink, 'medium')));
    final lineStyle = styles.xf(border: styles.border(bottom: _Line(theme.ink, 'medium')));
    sheet.addRow(height: 32, cells: <_Cell>[_Cell.text(1, titleText, style), for (var c = 2; c <= n; c++) _Cell.blank(c, lineStyle)], mergeTo: n);
  } else {
    final style = styles.xf(font: styles.font(size: 18, bold: true, color: theme.accent), halign: _H.left, valign: _V.center, border: styles.border(bottom: _Line(theme.accent, 'thick')));
    final lineStyle = styles.xf(border: styles.border(bottom: _Line(theme.accent, 'thick')));
    sheet.addRow(height: 32, cells: <_Cell>[_Cell.text(1, titleText, style), for (var c = 2; c <= n; c++) _Cell.blank(c, lineStyle)], mergeTo: n);
  }

  final sub = <String>[
    if ((table.subtitle ?? '').trim().isNotEmpty) table.subtitle!.trim(),
    if (b.showDate) 'Generated ${exportDate(now)}',
    if (b.preparedBy.trim().isNotEmpty) 'Prepared by ${b.preparedBy.trim()}',
  ];
  if (sub.isNotEmpty) {
    final style = styles.xf(font: styles.font(size: 10, color: theme.muted), halign: align, valign: _V.center);
    sheet.addRow(height: 20, cells: <_Cell>[_Cell.text(1, sub.join('   |   '), style)], mergeTo: n);
  }
  sheet.addRow(height: 8);

  // Summary.
  if (options.showSummary && table.summary.isNotEmpty) {
    final half = n >= 2 ? (n / 2).ceil() : 1;
    for (final s in table.summary) {
      final labelStyle = styles.xf(font: styles.font(size: 10, color: theme.muted), fill: styles.fill(theme.tint), halign: _H.left, indent: 1, valign: _V.center);
      final valueStyle = styles.xf(font: styles.font(size: 10, bold: true, color: theme.ink), fill: styles.fill(theme.tint), halign: _H.right, indent: 1, valign: _V.center);
      if (n == 1) {
        sheet.addRow(height: 19, cells: <_Cell>[_Cell.text(1, '${s.label}: ${s.value}', labelStyle)]);
      } else {
        final cells = <_Cell>[];
        cells.add(_Cell.text(1, s.label, labelStyle));
        for (var c = 2; c <= half; c++) {
          cells.add(_Cell.blank(c, labelStyle));
        }
        cells.add(_Cell.text(half + 1, s.value, valueStyle));
        for (var c = half + 2; c <= n; c++) {
          cells.add(_Cell.blank(c, valueStyle));
        }
        final row = sheet.addRow(height: 19, cells: cells);
        if (half > 1) sheet.merges.add('A$row:${_col(half)}$row');
        if (half + 1 < n) sheet.merges.add('${_col(half + 1)}$row:${_col(n)}$row');
      }
    }
    sheet.addRow(height: 8);
  }

  // Table header.
  final filledHeader = theme.look != TableLook.ruled;
  final headerRowIndex = sheet.nextRow;
  final headerCells = <_Cell>[];
  for (var c = 0; c < columns.length; c++) {
    final border = filledHeader
        ? styles.border(all: theme.look == TableLook.grid ? _Line(theme.onAccent == 0xFFFFFF ? mixColor(theme.accent, 0xFFFFFF, 0.35) : theme.rule, 'thin') : null)
        : styles.border(bottom: _Line(theme.accent, 'medium'));
    final style = styles.xf(
      font: styles.font(size: 10, bold: true, color: filledHeader ? theme.onAccent : theme.accent),
      fill: filledHeader ? styles.fill(theme.accent) : null,
      halign: _alignOf(columns[c].align),
      valign: _V.center,
      indent: columns[c].align == ExportAlign.left ? 1 : 0,
      wrap: true,
      border: border,
    );
    headerCells.add(_Cell.text(c + 1, columns[c].label, style));
  }
  sheet.addRow(height: 24, cells: headerCells);

  // Table body.
  var stripe = false;
  for (final row in shaped.rows) {
    final cells = <_Cell>[];
    for (var c = 0; c < columns.length; c++) {
      final cell = c < row.length ? row[c] : const ExportCell.empty();
      final border = theme.look == TableLook.grid ? styles.border(all: _Line(theme.rule, 'thin')) : styles.border(bottom: _Line(theme.rule, 'thin'));
      final style = styles.xf(
        font: styles.font(size: 10, color: theme.ink),
        fill: (theme.zebra && stripe) ? styles.fill(theme.tint) : null,
        halign: _alignOf(columns[c].align),
        valign: _V.top,
        indent: columns[c].align == ExportAlign.left ? 1 : 0,
        wrap: !cell.isNumber,
        border: border,
        numFmt: cell.isNumber ? (cell.format == ExportNumberFormat.integer ? 3 : (cell.format == ExportNumberFormat.decimal ? 4 : 0)) : 0,
      );
      cells.add(cell.isNumber ? _Cell.number(c + 1, cell.number!, style) : _Cell.text(c + 1, cell.text, style));
    }
    sheet.addRow(cells: cells);
    stripe = !stripe;
  }
  final lastDataRow = sheet.nextRow - 1;

  // Totals.
  final totals = shaped.totals;
  if (totals != null) {
    final cells = <_Cell>[];
    for (var c = 0; c < columns.length; c++) {
      final cell = c < totals.length ? totals[c] : const ExportCell.empty();
      final style = styles.xf(
        font: styles.font(size: 10, bold: true, color: theme.ink),
        fill: styles.fill(theme.tint),
        halign: _alignOf(columns[c].align),
        valign: _V.center,
        indent: columns[c].align == ExportAlign.left ? 1 : 0,
        border: styles.border(top: _Line(theme.ink, 'medium'), bottom: _Line(theme.ink, 'thin')),
        numFmt: cell.isNumber ? (cell.format == ExportNumberFormat.integer ? 3 : (cell.format == ExportNumberFormat.decimal ? 4 : 0)) : 0,
      );
      cells.add(cell.isNumber ? _Cell.number(c + 1, cell.number!, style) : _Cell.text(c + 1, cell.text, style));
    }
    sheet.addRow(height: 22, cells: cells);
  }

  // Notes.
  final notes = (table.notes ?? '').trim();
  if (notes.isNotEmpty) {
    sheet.addRow(height: 8);
    final style = styles.xf(font: styles.font(size: 9, italic: true, color: theme.muted), halign: _H.left, valign: _V.top, wrap: true);
    final lines = (notes.length / (totalPx / 6.5)).ceil().clamp(1, 12);
    sheet.addRow(height: 13.0 * lines + 4, cells: <_Cell>[_Cell.text(1, notes, style)], mergeTo: n);
  }

  // Pictures.
  final zip = ZipWriter();
  final hasPictures = pictures.isNotEmpty;
  final kinds = <String>{};
  final mediaNames = <String>[];
  if (hasPictures) {
    for (final p in pictures) {
      final bytes = p.name == 'banner' ? bannerBytes! : logoBytes!;
      final fileName = 'image_${p.name}.${p.info.extension}';
      mediaNames.add(fileName);
      kinds.add(p.info.extension);
      zip.addBytes('xl/media/$fileName', bytes);
    }
  }

  final sheetName = _sheetName(table.title);
  final contentTypes = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">')
    ..write('<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>')
    ..write('<Default Extension="xml" ContentType="application/xml"/>');
  for (final k in kinds) {
    contentTypes.write('<Default Extension="$k" ContentType="image/$k"/>');
  }
  contentTypes
    ..write('<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>')
    ..write('<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>')
    ..write('<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>');
  if (hasPictures) {
    contentTypes.write('<Override PartName="/xl/drawings/drawing1.xml" ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/>');
  }
  contentTypes.write('</Types>');
  zip.addText('[Content_Types].xml', contentTypes.toString());

  zip.addText(
    '_rels/.rels',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
    '</Relationships>',
  );

  final quoted = "'${sheetName.replaceAll("'", "''")}'";
  final printTitles = '<definedNames><definedName name="_xlnm.Print_Titles" localSheetId="0">${xmlEscape('$quoted!\$$headerRowIndex:\$$headerRowIndex')}</definedName></definedNames>';
  zip.addText(
    'xl/workbook.xml',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
    '<sheets><sheet name="${xmlEscape(sheetName)}" sheetId="1" r:id="rId1"/></sheets>'
    '$printTitles'
    '</workbook>',
  );
  zip.addText(
    'xl/_rels/workbook.xml.rels',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
    '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
    '</Relationships>',
  );
  zip.addText('xl/styles.xml', styles.toXml());

  final footerParts = <String>[
    if (options.branding.footer.trim().isNotEmpty) '&L${_footerText(options.branding.footer.trim())}',
    if (options.branding.pageNumbers) '&RPage &P of &N',
  ];
  final paperCode = switch (options.paper) { ExportPaper.a4 => 9, ExportPaper.letter => 1, ExportPaper.legal => 5 };

  final sheetXml = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">')
    ..write('<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>')
    ..write('<dimension ref="A1:${_col(n)}${sheet.nextRow - 1}"/>')
    ..write('<sheetViews><sheetView showGridLines="0" workbookViewId="0"/></sheetViews>')
    ..write('<sheetFormatPr defaultRowHeight="15"/>')
    ..write('<cols>');
  for (var c = 0; c < n; c++) {
    sheetXml.write('<col min="${c + 1}" max="${c + 1}" width="${widths[c < widths.length ? c : 0].toStringAsFixed(2)}" customWidth="1"/>');
  }
  sheetXml.write('</cols><sheetData>');
  sheetXml.write(sheet.rowsXml());
  sheetXml.write('</sheetData>');
  if (shaped.rows.isNotEmpty) {
    sheetXml.write('<autoFilter ref="A$headerRowIndex:${_col(n)}$lastDataRow"/>');
  }
  if (sheet.merges.isNotEmpty) {
    sheetXml.write('<mergeCells count="${sheet.merges.length}">');
    for (final m in sheet.merges) {
      sheetXml.write('<mergeCell ref="$m"/>');
    }
    sheetXml.write('</mergeCells>');
  }
  sheetXml
    ..write('<pageMargins left="0.5" right="0.5" top="0.6" bottom="0.7" header="0.3" footer="0.3"/>')
    ..write('<pageSetup paperSize="$paperCode" orientation="${options.landscape ? 'landscape' : 'portrait'}" fitToWidth="1" fitToHeight="0"/>');
  if (footerParts.isNotEmpty) {
    sheetXml.write('<headerFooter><oddFooter>${xmlEscape(footerParts.join())}</oddFooter></headerFooter>');
  }
  if (hasPictures) sheetXml.write('<drawing r:id="rId1"/>');
  sheetXml.write('</worksheet>');
  zip.addText('xl/worksheets/sheet1.xml', sheetXml.toString());

  if (hasPictures) {
    zip.addText(
      'xl/worksheets/_rels/sheet1.xml.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/drawing" Target="../drawings/drawing1.xml"/>'
      '</Relationships>',
    );
    final drawing = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<xdr:wsDr xmlns:xdr="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">');
    final rels = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">');
    for (var i = 0; i < pictures.length; i++) {
      final p = pictures[i];
      final cx = (p.width * 9525).round();
      final cy = (p.height * 9525).round();
      var anchorCol = 0;
      var remaining = p.leftPx < 0 ? 0.0 : p.leftPx;
      while (anchorCol < n - 1) {
        final colPx = widths[anchorCol] * 7 + 5;
        if (remaining < colPx) break;
        remaining -= colPx;
        anchorCol++;
      }
      final off = (remaining * 9525).round();
      drawing
        ..write('<xdr:oneCellAnchor><xdr:from><xdr:col>$anchorCol</xdr:col><xdr:colOff>$off</xdr:colOff><xdr:row>${p.row}</xdr:row><xdr:rowOff>${p.name == 'logo' ? 38100 : 0}</xdr:rowOff></xdr:from>')
        ..write('<xdr:ext cx="$cx" cy="$cy"/>')
        ..write('<xdr:pic><xdr:nvPicPr><xdr:cNvPr id="${i + 2}" name="Picture ${i + 1}"/><xdr:cNvPicPr><a:picLocks noChangeAspect="1"/></xdr:cNvPicPr></xdr:nvPicPr>')
        ..write('<xdr:blipFill><a:blip r:embed="rId${i + 1}"/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>')
        ..write('<xdr:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr></xdr:pic>')
        ..write('<xdr:clientData/></xdr:oneCellAnchor>');
      rels.write('<Relationship Id="rId${i + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/${mediaNames[i]}"/>');
    }
    drawing.write('</xdr:wsDr>');
    rels.write('</Relationships>');
    zip.addText('xl/drawings/drawing1.xml', drawing.toString());
    zip.addText('xl/drawings/_rels/drawing1.xml.rels', rels.toString());
  }

  return zip.build();
}

String _footerText(String s) => s.replaceAll('&', '&&');

String _sheetName(String title) {
  final cleaned = title.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
  final name = cleaned.isEmpty ? 'Export' : cleaned;
  return name.length > 31 ? name.substring(0, 31).trim() : name;
}

/// "A", "B", ... "AA".
String _col(int index) {
  var n = index;
  var s = '';
  while (n > 0) {
    final m = (n - 1) % 26;
    s = String.fromCharCode(65 + m) + s;
    n = (n - 1) ~/ 26;
  }
  return s;
}

enum _H { left, center, right }

enum _V { top, center }

_H _alignOf(ExportAlign a) => switch (a) { ExportAlign.left => _H.left, ExportAlign.center => _H.center, ExportAlign.right => _H.right };

class _Line {
  const _Line(this.color, this.style);

  final int color;
  final String style;
}

class _Picture {
  _Picture(this.row, this.width, this.height, this.name, this.info);

  final int row;
  final double width;
  final double height;
  final String name;
  final PictureInfo info;
  double leftPx = 0;
}

class _Cell {
  _Cell._(this.col, this.style, {this.text, this.number});

  factory _Cell.text(int col, String text, int style) => _Cell._(col, style, text: text);

  factory _Cell.number(int col, num value, int style) => _Cell._(col, style, number: value);

  factory _Cell.blank(int col, int style) => _Cell._(col, style);

  final int col;
  final int style;
  final String? text;
  final num? number;
}

class _SheetBuilder {
  _SheetBuilder(this.columns);

  final int columns;
  final List<String> merges = <String>[];
  final StringBuffer _rows = StringBuffer();
  int nextRow = 1;

  /// Adds a row and returns its number.
  int addRow({double? height, List<_Cell> cells = const <_Cell>[], int? mergeTo}) {
    final r = nextRow++;
    _rows.write('<row r="$r"');
    if (height != null) _rows.write(' ht="${height.toStringAsFixed(1)}" customHeight="1"');
    _rows.write('>');
    for (final c in cells) {
      final ref = '${_col(c.col)}$r';
      if (c.number != null) {
        _rows.write('<c r="$ref" s="${c.style}"><v>${_num(c.number!)}</v></c>');
      } else if (c.text != null && c.text!.isNotEmpty) {
        _rows.write('<c r="$ref" s="${c.style}" t="inlineStr"><is><t xml:space="preserve">${xmlEscape(c.text!)}</t></is></c>');
      } else {
        _rows.write('<c r="$ref" s="${c.style}"/>');
      }
    }
    _rows.write('</row>');
    if (mergeTo != null && mergeTo > 1) merges.add('A$r:${_col(mergeTo)}$r');
    return r;
  }

  String rowsXml() => _rows.toString();

  String _num(num v) {
    if (v is int) return '$v';
    final d = v.toDouble();
    if (d == d.truncateToDouble() && d.abs() < 1e15) return d.toStringAsFixed(0);
    return d.toString();
  }
}

/// Fonts, fills, borders and cell formats of the workbook, each added once.
class _StyleBook {
  _StyleBook(this.theme) {
    // Slot 0 of each list is the default and slot 1 of fills is required by the file format.
    _fonts.add(_fontXml(size: 10, color: theme.ink));
    _fills.add('<fill><patternFill patternType="none"/></fill>');
    _fills.add('<fill><patternFill patternType="gray125"/></fill>');
    _borders.add('<border><left/><right/><top/><bottom/><diagonal/></border>');
    _xfs.add('<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>');
  }

  final ExportTheme theme;
  final List<String> _fonts = <String>[];
  final List<String> _fills = <String>[];
  final List<String> _borders = <String>[];
  final List<String> _xfs = <String>[];

  String get _family => switch (theme.font) { ThemeFont.sans => 'Arial', ThemeFont.serif => 'Georgia', ThemeFont.mono => 'Courier New' };

  String _fontXml({required double size, bool bold = false, bool italic = false, required int color}) {
    return '<font>${bold ? '<b/>' : ''}${italic ? '<i/>' : ''}<sz val="$size"/><color rgb="FF${hexOf(color)}"/><name val="$_family"/></font>';
  }

  int _index(List<String> list, String xml) {
    final i = list.indexOf(xml);
    if (i >= 0) return i;
    list.add(xml);
    return list.length - 1;
  }

  int font({double size = 10, bool bold = false, bool italic = false, required int color}) => _index(_fonts, _fontXml(size: size, bold: bold, italic: italic, color: color));

  int fill(int color) => _index(_fills, '<fill><patternFill patternType="solid"><fgColor rgb="FF${hexOf(color)}"/><bgColor indexed="64"/></patternFill></fill>');

  int border({_Line? left, _Line? right, _Line? top, _Line? bottom, _Line? all}) {
    String side(String name, _Line? line) {
      final l = line ?? all;
      return l == null ? '<$name/>' : '<$name style="${l.style}"><color rgb="FF${hexOf(l.color)}"/></$name>';
    }

    return _index(_borders, '<border>${side('left', left)}${side('right', right)}${side('top', top)}${side('bottom', bottom)}<diagonal/></border>');
  }

  int xf({int font = 0, int? fill, int? border, int numFmt = 0, _H halign = _H.left, _V valign = _V.top, bool wrap = false, int indent = 0}) {
    final h = switch (halign) { _H.left => 'left', _H.center => 'center', _H.right => 'right' };
    final v = switch (valign) { _V.top => 'top', _V.center => 'center' };
    final xml = '<xf numFmtId="$numFmt" fontId="$font" fillId="${fill ?? 0}" borderId="${border ?? 0}" xfId="0"'
        '${numFmt != 0 ? ' applyNumberFormat="1"' : ''} applyFont="1"${fill != null ? ' applyFill="1"' : ''}${border != null ? ' applyBorder="1"' : ''} applyAlignment="1">'
        '<alignment horizontal="$h" vertical="$v"${wrap ? ' wrapText="1"' : ''}${indent > 0 ? ' indent="$indent"' : ''}/></xf>';
    return _index(_xfs, xml);
  }

  String toXml() {
    final b = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">')
      ..write('<fonts count="${_fonts.length}">${_fonts.join()}</fonts>')
      ..write('<fills count="${_fills.length}">${_fills.join()}</fills>')
      ..write('<borders count="${_borders.length}">${_borders.join()}</borders>')
      ..write('<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>')
      ..write('<cellXfs count="${_xfs.length}">${_xfs.join()}</cellXfs>')
      ..write('<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>')
      ..write('</styleSheet>');
    return b.toString();
  }
}
