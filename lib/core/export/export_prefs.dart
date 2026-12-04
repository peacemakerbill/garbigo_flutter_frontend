import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'export_models.dart';

/// Which logo goes on the document.
enum ExportLogoChoice { none, custom }

/// What the person chose last time, so the next export starts the same way. Kept on this device.
class ExportPrefs {
  ExportPrefs({
    this.format = ExportFormat.pdf,
    this.themeId = 'garbigo',
    this.accent,
    this.paper = ExportPaper.a4,
    this.showSummary = true,
    this.showTotals = true,
    this.rowNumbers = false,
    this.organization = '',
    this.tagline = '',
    this.contact = '',
    this.footer = '',
    this.preparedBy = '',
    this.watermark = '',
    this.showDate = true,
    this.pageNumbers = true,
    this.logo = ExportLogoChoice.none,
    this.customLogo,
    this.banner,
  });

  ExportFormat format;
  String themeId;

  /// 0xRRGGBB, or null for the theme's own colour.
  int? accent;
  ExportPaper paper;
  bool showSummary;
  bool showTotals;
  bool rowNumbers;
  String organization;
  String tagline;
  String contact;
  String footer;
  String preparedBy;
  String watermark;
  bool showDate;
  bool pageNumbers;
  ExportLogoChoice logo;
  Uint8List? customLogo;
  Uint8List? banner;

  static const String _p = 'export.';

  static Future<ExportPrefs> load() async {
    final out = ExportPrefs();
    try {
      final p = await SharedPreferences.getInstance();
      out.format = ExportFormat.values.firstWhere((f) => f.name == p.getString('${_p}format'), orElse: () => ExportFormat.pdf);
      out.themeId = p.getString('${_p}theme') ?? out.themeId;
      final accent = p.getInt('${_p}accent');
      out.accent = (accent == null || accent < 0) ? null : accent;
      out.paper = ExportPaper.values.firstWhere((x) => x.name == p.getString('${_p}paper'), orElse: () => ExportPaper.a4);
      out.showSummary = p.getBool('${_p}summary') ?? true;
      out.showTotals = p.getBool('${_p}totals') ?? true;
      out.rowNumbers = p.getBool('${_p}rowNumbers') ?? false;
      out.organization = p.getString('${_p}organization') ?? '';
      out.tagline = p.getString('${_p}tagline') ?? '';
      out.contact = p.getString('${_p}contact') ?? '';
      out.footer = p.getString('${_p}footer') ?? '';
      out.preparedBy = p.getString('${_p}preparedBy') ?? '';
      out.watermark = p.getString('${_p}watermark') ?? '';
      out.showDate = p.getBool('${_p}showDate') ?? true;
      out.pageNumbers = p.getBool('${_p}pageNumbers') ?? true;
      out.logo = ExportLogoChoice.values.firstWhere((x) => x.name == p.getString('${_p}logo'), orElse: () => ExportLogoChoice.none);
      final logo = p.getString('${_p}customLogo');
      if (logo != null && logo.isNotEmpty) out.customLogo = base64Decode(logo);
      final banner = p.getString('${_p}banner');
      if (banner != null && banner.isNotEmpty) out.banner = base64Decode(banner);
      if (out.logo == ExportLogoChoice.custom && out.customLogo == null) out.logo = ExportLogoChoice.none;
    } catch (_) {
      // Unreadable storage: start from the defaults.
    }
    return out;
  }

  Future<void> save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('${_p}format', format.name);
      await p.setString('${_p}theme', themeId);
      await p.setInt('${_p}accent', accent ?? -1);
      await p.setString('${_p}paper', paper.name);
      await p.setBool('${_p}summary', showSummary);
      await p.setBool('${_p}totals', showTotals);
      await p.setBool('${_p}rowNumbers', rowNumbers);
      await p.setString('${_p}organization', organization);
      await p.setString('${_p}tagline', tagline);
      await p.setString('${_p}contact', contact);
      await p.setString('${_p}footer', footer);
      await p.setString('${_p}preparedBy', preparedBy);
      await p.setString('${_p}watermark', watermark);
      await p.setBool('${_p}showDate', showDate);
      await p.setBool('${_p}pageNumbers', pageNumbers);
      await p.setString('${_p}logo', logo.name);
      await p.setString('${_p}customLogo', customLogo == null ? '' : base64Encode(customLogo!));
      await p.setString('${_p}banner', banner == null ? '' : base64Encode(banner!));
    } catch (_) {
      // The choices are a convenience. Failing to keep them does not stop the export.
    }
  }
}
