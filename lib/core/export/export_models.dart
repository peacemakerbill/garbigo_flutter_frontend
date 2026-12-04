import 'dart:typed_data';

import 'export_themes.dart';

// The pieces every export is made of. A screen describes what it has as an [ExportTable]. The person picks a format and a
// look. The builders in this folder turn the two into a file. Nothing here depends on Flutter, so it also runs in tests.

/// The file kinds a table can become.
enum ExportFormat {
  pdf('PDF', 'pdf', 'application/pdf', 'A page to read, print or send'),
  excel('Excel', 'xlsx', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'A spreadsheet to sort and calculate with'),
  word('Word', 'docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'A document to edit and add to'),
  csv('CSV', 'csv', 'text/csv', 'Plain data for other programs'),
  txt('Text', 'txt', 'text/plain', 'Plain readable text, opens anywhere');

  const ExportFormat(this.label, this.extension, this.mime, this.hint);

  final String label;
  final String extension;
  final String mime;
  final String hint;
}

enum ExportAlign { left, center, right }

/// How a number is written in a spreadsheet.
enum ExportNumberFormat { none, integer, decimal }

/// Paper sizes, in millimetres.
enum ExportPaper {
  a4('A4', 210, 297),
  letter('Letter', 215.9, 279.4),
  legal('Legal', 215.9, 355.6);

  const ExportPaper(this.label, this.widthMm, this.heightMm);

  final String label;
  final double widthMm;
  final double heightMm;
}

class ExportColumn {
  const ExportColumn(this.key, this.label, {this.align = ExportAlign.left, this.weight});

  final String key;
  final String label;
  final ExportAlign align;

  /// Share of the table width. Null lets the builder size the column from what it holds.
  final double? weight;

  ExportColumn copyWith({String? label, ExportAlign? align}) => ExportColumn(key, label ?? this.label, align: align ?? this.align, weight: weight);
}

/// One cell. [text] is what a person reads. [number] is set for amounts and counts, so a spreadsheet gets a real number it
/// can add up and a CSV gets the plain value.
class ExportCell {
  const ExportCell(this.text, {this.number, this.format = ExportNumberFormat.none});

  const ExportCell.empty()
      : text = '',
        number = null,
        format = ExportNumberFormat.none;

  final String text;
  final num? number;
  final ExportNumberFormat format;

  bool get isNumber => number != null;
}

/// A line above the table, such as "Opening balance".
class ExportSummaryLine {
  const ExportSummaryLine(this.label, this.value, {this.emphasis = false});

  final String label;
  final String value;
  final bool emphasis;
}

/// What is being exported.
class ExportTable {
  const ExportTable({
    required this.title,
    required this.columns,
    required this.rows,
    this.subtitle,
    this.summary = const <ExportSummaryLine>[],
    this.totals,
    this.notes,
    this.fileStem,
  });

  final String title;
  final String? subtitle;
  final List<ExportColumn> columns;
  final List<List<ExportCell>> rows;
  final List<ExportSummaryLine> summary;

  /// A last row that adds things up. One cell per column.
  final List<ExportCell>? totals;
  final String? notes;

  /// The start of the file name, before the date. Defaults to the title.
  final String? fileStem;

  ExportTable copyWith({List<ExportColumn>? columns, List<List<ExportCell>>? rows, List<ExportCell>? totals, bool dropTotals = false}) {
    return ExportTable(
      title: title,
      subtitle: subtitle,
      columns: columns ?? this.columns,
      rows: rows ?? this.rows,
      summary: summary,
      totals: dropTotals ? null : (totals ?? this.totals),
      notes: notes,
      fileStem: fileStem,
    );
  }
}

/// Who the document is from and what goes round the table: the logo, the names, the footer.
class ExportBranding {
  const ExportBranding({
    this.organization = '',
    this.tagline = '',
    this.contact = '',
    this.footer = '',
    this.preparedBy = '',
    this.watermark = '',
    this.logo,
    this.banner,
    this.showDate = true,
    this.pageNumbers = true,
  });

  final String organization;
  final String tagline;

  /// An address, phone number or website, one line under the names.
  final String contact;

  /// A line at the bottom of every page.
  final String footer;
  final String preparedBy;

  /// Large faint text across each page of a PDF, such as CONFIDENTIAL. Empty for none.
  final String watermark;

  /// A PNG or JPEG picture.
  final Uint8List? logo;

  /// A wide PNG or JPEG picture across the top.
  final Uint8List? banner;
  final bool showDate;
  final bool pageNumbers;

  bool get hasNames => organization.trim().isNotEmpty || tagline.trim().isNotEmpty || contact.trim().isNotEmpty;

  ExportBranding copyWith({
    String? organization,
    String? tagline,
    String? contact,
    String? footer,
    String? preparedBy,
    String? watermark,
    Uint8List? logo,
    bool clearLogo = false,
    Uint8List? banner,
    bool clearBanner = false,
    bool? showDate,
    bool? pageNumbers,
  }) {
    return ExportBranding(
      organization: organization ?? this.organization,
      tagline: tagline ?? this.tagline,
      contact: contact ?? this.contact,
      footer: footer ?? this.footer,
      preparedBy: preparedBy ?? this.preparedBy,
      watermark: watermark ?? this.watermark,
      logo: clearLogo ? null : (logo ?? this.logo),
      banner: clearBanner ? null : (banner ?? this.banner),
      showDate: showDate ?? this.showDate,
      pageNumbers: pageNumbers ?? this.pageNumbers,
    );
  }
}

/// Font files for a PDF, so any language and the currency signs print. Without them a PDF uses the built in fonts, which
/// only cover Western European letters.
class ExportFonts {
  const ExportFonts({this.sans, this.sansBold, this.serif, this.serifBold, this.mono, this.monoBold});

  final Uint8List? sans;
  final Uint8List? sansBold;
  final Uint8List? serif;
  final Uint8List? serifBold;
  final Uint8List? mono;
  final Uint8List? monoBold;
}

/// What the person chose.
class ExportOptions {
  const ExportOptions({
    required this.format,
    required this.theme,
    this.branding = const ExportBranding(),
    this.landscape = false,
    this.paper = ExportPaper.a4,
    this.showSummary = true,
    this.showTotals = true,
    this.rowNumbers = false,
    this.generatedBy = 'Garbigo',
    this.fonts = const ExportFonts(),
  });

  final ExportFormat format;
  final ExportTheme theme;
  final ExportBranding branding;
  final bool landscape;
  final ExportPaper paper;
  final bool showSummary;
  final bool showTotals;
  final bool rowNumbers;

  /// Written small at the bottom of a PDF or Word page.
  final String generatedBy;
  final ExportFonts fonts;
}

/// A finished file.
class ExportFile {
  const ExportFile({required this.name, required this.bytes, required this.mime});

  final String name;
  final Uint8List bytes;
  final String mime;
}
