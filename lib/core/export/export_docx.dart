import 'dart:typed_data';

import 'export_models.dart';
import 'export_support.dart';
import 'export_themes.dart';
import 'picture_info.dart';
import 'zip_writer.dart';

const String _nsW = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const String _nsR = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

/// A Word document: the logo, the names, the title, the summary and the table in the chosen theme, with the footer and page
/// numbers. The table header repeats on every page, and rows do not split across pages.
Uint8List buildDocx(ExportTable table, ExportOptions options) {
  final theme = options.theme;
  final b = options.branding;
  final shaped = shapeTable(table, options);
  final columns = shaped.columns;
  final now = DateTime.now();

  final short = (options.paper.widthMm * 56.6929).round();
  final long = (options.paper.heightMm * 56.6929).round();
  final pageW = options.landscape ? long : short;
  final pageH = options.landscape ? short : long;
  const margin = 1000;
  final usable = pageW - margin * 2;
  final usablePx = usable / 15.0; // a pixel is 15 twips
  final font = switch (theme.font) { ThemeFont.sans => 'Arial', ThemeFont.serif => 'Georgia', ThemeFont.mono => 'Courier New' };

  final media = <String, Uint8List>{};
  final imageRels = <String, String>{};
  var nextImage = 1;

  String picture(Uint8List bytes, PictureInfo info, double widthPx, double heightPx, String name, {String align = 'left'}) {
    final fileName = 'image$nextImage.${info.extension}';
    final rid = 'rIdImg$nextImage';
    nextImage++;
    media[fileName] = bytes;
    imageRels[rid] = fileName;
    final cx = (widthPx * 9525).round();
    final cy = (heightPx * 9525).round();
    return '<w:p><w:pPr><w:spacing w:after="80"/><w:jc w:val="$align"/></w:pPr><w:r><w:drawing>'
        '<wp:inline distT="0" distB="0" distL="0" distR="0"><wp:extent cx="$cx" cy="$cy"/><wp:docPr id="${nextImage + 10}" name="$name"/>'
        '<wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect="1"/></wp:cNvGraphicFramePr>'
        '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic>'
        '<pic:nvPicPr><pic:cNvPr id="0" name="$fileName"/><pic:cNvPicPr/></pic:nvPicPr>'
        '<pic:blipFill><a:blip r:embed="$rid"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
        '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>'
        '</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>';
  }

  String run(String text, {double size = 10, bool bold = false, bool italic = false, required int color}) {
    return '<w:r><w:rPr><w:rFonts w:ascii="$font" w:hAnsi="$font" w:cs="$font"/>${bold ? '<w:b/>' : ''}${italic ? '<w:i/>' : ''}'
        '<w:color w:val="${hexOf(color)}"/><w:sz w:val="${(size * 2).round()}"/><w:szCs w:val="${(size * 2).round()}"/></w:rPr>'
        '<w:t xml:space="preserve">${xmlEscape(text)}</w:t></w:r>';
  }

  String para(String runs, {String align = 'left', int before = 0, int after = 0, String? border}) {
    return '<w:p><w:pPr>${border ?? ''}<w:spacing w:before="$before" w:after="$after"/><w:jc w:val="$align"/></w:pPr>$runs</w:p>';
  }

  final body = StringBuffer();
  final align = theme.layout == HeaderLayout.centered ? 'center' : 'left';

  if (b.banner != null) {
    final info = readPictureInfo(b.banner!);
    if (info != null) {
      final (w, h) = info.fit(usablePx, 120);
      body.write(picture(b.banner!, info, w, h, 'Banner', align: align));
    }
  }
  if (b.logo != null) {
    final info = readPictureInfo(b.logo!);
    if (info != null) {
      final (w, h) = info.fit(190, 64);
      body.write(picture(b.logo!, info, w, h, 'Logo', align: align));
    }
  }
  if (b.organization.trim().isNotEmpty) body.write(para(run(b.organization.trim(), size: 13, bold: true, color: theme.ink), align: align));
  if (b.tagline.trim().isNotEmpty) body.write(para(run(b.tagline.trim(), size: 10, color: theme.muted), align: align));
  if (b.contact.trim().isNotEmpty) body.write(para(run(b.contact.trim(), size: 9, color: theme.muted), align: align));
  if (b.hasNames || b.logo != null || b.banner != null) body.write(para('', after: 120));

  // Title.
  if (theme.layout == HeaderLayout.band) {
    body.write(
      '<w:tbl><w:tblPr><w:tblW w:w="$usable" w:type="dxa"/><w:tblLayout w:type="fixed"/>'
      '<w:tblCellMar><w:top w:w="140" w:type="dxa"/><w:left w:w="200" w:type="dxa"/><w:bottom w:w="140" w:type="dxa"/><w:right w:w="200" w:type="dxa"/></w:tblCellMar></w:tblPr>'
      '<w:tblGrid><w:gridCol w:w="$usable"/></w:tblGrid><w:tr><w:tc><w:tcPr><w:tcW w:w="$usable" w:type="dxa"/>'
      '<w:shd w:val="clear" w:color="auto" w:fill="${hexOf(theme.accent)}"/></w:tcPr>'
      '${para(run(table.title, size: 20, bold: true, color: theme.onAccent))}</w:tc></w:tr></w:tbl>',
    );
  } else if (theme.layout == HeaderLayout.centered) {
    body.write(para(run(table.title, size: 20, bold: true, color: theme.ink), align: 'center', after: 60, border: '<w:pBdr><w:bottom w:val="single" w:sz="12" w:space="4" w:color="${hexOf(theme.ink)}"/></w:pBdr>'));
  } else {
    body.write(para(run(table.title, size: 20, bold: true, color: theme.accent), after: 60, border: '<w:pBdr><w:bottom w:val="single" w:sz="24" w:space="4" w:color="${hexOf(theme.accent)}"/></w:pBdr>'));
  }

  final sub = <String>[
    if ((table.subtitle ?? '').trim().isNotEmpty) table.subtitle!.trim(),
    if (b.showDate) 'Generated ${exportDate(now)}',
    if (b.preparedBy.trim().isNotEmpty) 'Prepared by ${b.preparedBy.trim()}',
  ];
  if (sub.isNotEmpty) body.write(para(run(sub.join('   |   '), size: 9.5, color: theme.muted), align: align, before: 80, after: 160));

  // Summary.
  if (options.showSummary && table.summary.isNotEmpty) {
    final left = (usable * 0.62).round();
    final right = usable - left;
    body.write('<w:tbl><w:tblPr><w:tblW w:w="$usable" w:type="dxa"/><w:tblLayout w:type="fixed"/>'
        '<w:tblCellMar><w:top w:w="50" w:type="dxa"/><w:left w:w="160" w:type="dxa"/><w:bottom w:w="50" w:type="dxa"/><w:right w:w="160" w:type="dxa"/></w:tblCellMar></w:tblPr>'
        '<w:tblGrid><w:gridCol w:w="$left"/><w:gridCol w:w="$right"/></w:tblGrid>');
    for (final s in table.summary) {
      body.write('<w:tr><w:trPr><w:cantSplit/></w:trPr>'
          '<w:tc><w:tcPr><w:tcW w:w="$left" w:type="dxa"/><w:shd w:val="clear" w:color="auto" w:fill="${hexOf(theme.tint)}"/></w:tcPr>${para(run(s.label, size: 10, bold: s.emphasis, color: s.emphasis ? theme.ink : theme.muted))}</w:tc>'
          '<w:tc><w:tcPr><w:tcW w:w="$right" w:type="dxa"/><w:shd w:val="clear" w:color="auto" w:fill="${hexOf(theme.tint)}"/></w:tcPr>${para(run(s.value, size: 10, bold: true, color: theme.ink), align: 'right')}</w:tc></w:tr>');
    }
    body.write('</w:tbl>');
    body.write(para('', after: 160));
  }

  // Table.
  final weights = columnWeights(table.copyWith(columns: columns, rows: shaped.rows, totals: shaped.totals));
  final totalWeight = weights.fold<double>(0, (a, w) => a + w);
  final widths = <int>[for (final w in weights) (usable * w / totalWeight).floor()];
  final gridSum = widths.fold<int>(0, (a, w) => a + w);
  if (widths.isNotEmpty) widths[widths.length - 1] += usable - gridSum;

  String borderXml(String name, String color, int size) => '<w:$name w:val="single" w:sz="$size" w:space="0" w:color="$color"/>';
  final ruleHex = hexOf(theme.rule);
  final tblBorders = switch (theme.look) {
    TableLook.grid => '<w:tblBorders>${borderXml('top', ruleHex, 6)}${borderXml('left', ruleHex, 6)}${borderXml('bottom', ruleHex, 6)}${borderXml('right', ruleHex, 6)}${borderXml('insideH', ruleHex, 6)}${borderXml('insideV', ruleHex, 6)}</w:tblBorders>',
    TableLook.filled => '<w:tblBorders>${borderXml('bottom', ruleHex, 6)}${borderXml('insideH', ruleHex, 6)}</w:tblBorders>',
    TableLook.ruled => '<w:tblBorders>${borderXml('bottom', hexOf(theme.accent), 8)}${borderXml('insideH', ruleHex, 4)}</w:tblBorders>',
  };

  String cell(ExportCell c, int width, ExportAlign a, {bool bold = false, int? fill, int? color, double size = 9.5, String? borders}) {
    final jc = switch (a) { ExportAlign.left => 'left', ExportAlign.center => 'center', ExportAlign.right => 'right' };
    return '<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/>${borders ?? ''}${fill == null ? '' : '<w:shd w:val="clear" w:color="auto" w:fill="${hexOf(fill)}"/>'}</w:tcPr>'
        '${para(run(c.text, size: size, bold: bold, color: color ?? theme.ink), align: jc)}</w:tc>';
  }

  final filledHeader = theme.look != TableLook.ruled;
  final headerBorders = theme.look == TableLook.ruled ? '<w:tcBorders>${borderXml('bottom', hexOf(theme.accent), 12)}</w:tcBorders>' : null;
  body.write('<w:tbl><w:tblPr><w:tblW w:w="$usable" w:type="dxa"/>$tblBorders<w:tblLayout w:type="fixed"/>'
      '<w:tblCellMar><w:top w:w="70" w:type="dxa"/><w:left w:w="110" w:type="dxa"/><w:bottom w:w="70" w:type="dxa"/><w:right w:w="110" w:type="dxa"/></w:tblCellMar></w:tblPr>');
  body.write('<w:tblGrid>${widths.map((w) => '<w:gridCol w:w="$w"/>').join()}</w:tblGrid>');
  body.write('<w:tr><w:trPr><w:cantSplit/><w:tblHeader/></w:trPr>');
  for (var c = 0; c < columns.length; c++) {
    body.write(cell(ExportCell(columns[c].label), widths[c], columns[c].align, bold: true, fill: filledHeader ? theme.accent : null, color: filledHeader ? theme.onAccent : theme.accent, borders: headerBorders));
  }
  body.write('</w:tr>');
  var stripe = false;
  for (final row in shaped.rows) {
    body.write('<w:tr><w:trPr><w:cantSplit/></w:trPr>');
    for (var c = 0; c < columns.length; c++) {
      final value = c < row.length ? row[c] : const ExportCell.empty();
      body.write(cell(value, widths[c], columns[c].align, fill: (theme.zebra && stripe) ? theme.tint : null));
    }
    body.write('</w:tr>');
    stripe = !stripe;
  }
  final totals = shaped.totals;
  if (totals != null) {
    body.write('<w:tr><w:trPr><w:cantSplit/></w:trPr>');
    for (var c = 0; c < columns.length; c++) {
      final value = c < totals.length ? totals[c] : const ExportCell.empty();
      body.write(cell(value, widths[c], columns[c].align, bold: true, fill: theme.tint, borders: '<w:tcBorders>${borderXml('top', hexOf(theme.ink), 12)}</w:tcBorders>'));
    }
    body.write('</w:tr>');
  }
  body.write('</w:tbl>');

  final notes = (table.notes ?? '').trim();
  if (notes.isNotEmpty) body.write(para(run(notes, size: 9, italic: true, color: theme.muted), before: 160));
  if (shaped.rows.isEmpty) body.write(para(run('Nothing to list.', size: 10, color: theme.muted), before: 120));
  body.write(para(''));

  final sect = '<w:sectPr><w:footerReference w:type="default" r:id="rIdFooter"/>'
      '<w:pgSz w:w="$pageW" w:h="$pageH"${options.landscape ? ' w:orient="landscape"' : ''}/>'
      '<w:pgMar w:top="$margin" w:right="$margin" w:bottom="$margin" w:left="$margin" w:header="500" w:footer="500" w:gutter="0"/></w:sectPr>';

  final document = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:document xmlns:w="$_nsW" xmlns:r="$_nsR" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
      'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
      '<w:body>$body$sect</w:body></w:document>';

  final footerLeft = b.footer.trim().isNotEmpty ? b.footer.trim() : (options.generatedBy.trim().isNotEmpty ? 'Generated by ${options.generatedBy.trim()}' : '');
  final pageField = b.pageNumbers
      ? '<w:r><w:tab/></w:r>${run('Page ', size: 8.5, color: theme.muted)}'
          '<w:fldSimple w:instr=" PAGE "><w:r><w:rPr><w:sz w:val="17"/><w:color w:val="${hexOf(theme.muted)}"/></w:rPr><w:t>1</w:t></w:r></w:fldSimple>'
          '${run(' of ', size: 8.5, color: theme.muted)}'
          '<w:fldSimple w:instr=" NUMPAGES "><w:r><w:rPr><w:sz w:val="17"/><w:color w:val="${hexOf(theme.muted)}"/></w:rPr><w:t>1</w:t></w:r></w:fldSimple>'
      : '';
  final footer = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:ftr xmlns:w="$_nsW" xmlns:r="$_nsR"><w:p><w:pPr>'
      '<w:pBdr><w:top w:val="single" w:sz="4" w:space="6" w:color="$ruleHex"/></w:pBdr>'
      '<w:tabs><w:tab w:val="right" w:pos="$usable"/></w:tabs></w:pPr>'
      '${footerLeft.isEmpty ? '' : run(footerLeft, size: 8.5, color: theme.muted)}$pageField</w:p></w:ftr>';

  final styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="$_nsW"><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="$font" w:hAnsi="$font" w:cs="$font"/>'
      '<w:sz w:val="20"/><w:szCs w:val="20"/><w:lang w:val="en-GB"/></w:rPr></w:rPrDefault>'
      '<w:pPrDefault><w:pPr><w:spacing w:after="0" w:line="260" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>'
      '<w:style w:type="table" w:default="1" w:styleId="TableNormal"><w:name w:val="Normal Table"/><w:uiPriority w:val="99"/><w:semiHidden/>'
      '<w:tblPr><w:tblInd w:w="0" w:type="dxa"/><w:tblCellMar><w:top w:w="0" w:type="dxa"/><w:left w:w="108" w:type="dxa"/><w:bottom w:w="0" w:type="dxa"/><w:right w:w="108" w:type="dxa"/></w:tblCellMar></w:tblPr></w:style>'
      '</w:styles>';

  final zip = ZipWriter();
  final kinds = <String>{for (final f in media.keys) f.split('.').last};
  final types = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">')
    ..write('<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>')
    ..write('<Default Extension="xml" ContentType="application/xml"/>');
  for (final k in kinds) {
    types.write('<Default Extension="$k" ContentType="image/$k"/>');
  }
  types
    ..write('<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>')
    ..write('<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>')
    ..write('<Override PartName="/word/footer1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>')
    ..write('</Types>');
  zip.addText('[Content_Types].xml', types.toString());
  zip.addText(
    '_rels/.rels',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
    '</Relationships>',
  );
  final rels = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">')
    ..write('<Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>')
    ..write('<Relationship Id="rIdFooter" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Target="footer1.xml"/>');
  imageRels.forEach((rid, file) {
    rels.write('<Relationship Id="$rid" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/$file"/>');
  });
  rels.write('</Relationships>');
  zip.addText('word/_rels/document.xml.rels', rels.toString());
  zip.addText('word/document.xml', document);
  zip.addText('word/styles.xml', styles);
  zip.addText('word/footer1.xml', footer);
  media.forEach((file, bytes) => zip.addBytes('word/media/$file', bytes));
  return zip.build();
}
