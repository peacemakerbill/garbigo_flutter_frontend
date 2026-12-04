import 'dart:math' as math;

// The looks a document can have. A theme is colours, how the top of the page is laid out, how the table is drawn and which
// kind of letters are used. The person can change the accent colour of any theme.

/// How the top of the document is laid out.
enum HeaderLayout {
  /// A coloured band across the top with the title in it.
  band,

  /// The title in the accent colour over a thick line, names on the right.
  plain,

  /// Everything centred, like a formal statement.
  centered,
}

/// How the table is drawn.
enum TableLook {
  /// A coloured header row and light lines between rows.
  filled,

  /// No colour, a line under the header and between rows.
  ruled,

  /// Lines round every cell and a coloured header row.
  grid,
}

enum ThemeFont { sans, serif, mono }

class ExportTheme {
  const ExportTheme({
    required this.id,
    required this.name,
    required this.description,
    required this.accent,
    required this.layout,
    required this.look,
    required this.font,
    this.ink = 0x1F2430,
    this.muted = 0x6B7280,
    this.rule = 0xD9DCE3,
    this.zebra = true,
  });

  final String id;
  final String name;
  final String description;

  /// Colours are 0xRRGGBB.
  final int accent;
  final HeaderLayout layout;
  final TableLook look;
  final ThemeFont font;
  final int ink;
  final int muted;
  final int rule;
  final bool zebra;

  /// A very light version of the accent, for alternate rows and summary boxes.
  int get tint => mixColor(accent, 0xFFFFFF, 0.9);

  /// A light version of the accent, for lines.
  int get softLine => mixColor(accent, 0xFFFFFF, 0.7);

  /// White or near black, whichever reads on the accent colour.
  int get onAccent => luminance(accent) > 0.55 ? 0x16181D : 0xFFFFFF;

  ExportTheme withAccent(int? color) {
    if (color == null) return this;
    return ExportTheme(
      id: id,
      name: name,
      description: description,
      accent: color,
      layout: layout,
      look: look,
      font: font,
      ink: ink,
      muted: muted,
      rule: rule,
      zebra: zebra,
    );
  }
}

/// [a] mixed with [b]. [amount] is how much of [b], from 0 to 1.
int mixColor(int a, int b, double amount) {
  int channel(int shift) {
    final x = (a >> shift) & 0xFF;
    final y = (b >> shift) & 0xFF;
    return (x + (y - x) * amount).round().clamp(0, 255);
  }

  return (channel(16) << 16) | (channel(8) << 8) | channel(0);
}

/// How light a colour looks, from 0 (black) to 1 (white).
double luminance(int c) {
  double lin(int v) {
    final s = v / 255;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = lin((c >> 16) & 0xFF);
  final g = lin((c >> 8) & 0xFF);
  final b = lin(c & 0xFF);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

/// "RRGGBB" for a colour.
String hexOf(int color) => (color & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

/// The themes on offer.
const List<ExportTheme> exportThemes = <ExportTheme>[
  ExportTheme(
    id: 'garbigo',
    name: 'Garbigo',
    description: 'Green band with the brand colours. The everyday choice.',
    accent: 0x0E5A3A,
    layout: HeaderLayout.band,
    look: TableLook.filled,
    font: ThemeFont.sans,
  ),
  ExportTheme(
    id: 'classic',
    name: 'Classic',
    description: 'Centred title, serif letters and plain lines. Prints well in black and white.',
    accent: 0x1B2A41,
    layout: HeaderLayout.centered,
    look: TableLook.ruled,
    font: ThemeFont.serif,
    zebra: false,
  ),
  ExportTheme(
    id: 'modern',
    name: 'Modern',
    description: 'Indigo band, filled header and soft stripes.',
    accent: 0x3F4BC4,
    layout: HeaderLayout.band,
    look: TableLook.filled,
    font: ThemeFont.sans,
  ),
  ExportTheme(
    id: 'minimal',
    name: 'Minimal',
    description: 'Lots of white, thin grey lines, one quiet accent.',
    accent: 0x475569,
    layout: HeaderLayout.plain,
    look: TableLook.ruled,
    font: ThemeFont.sans,
    zebra: false,
  ),
  ExportTheme(
    id: 'ledger',
    name: 'Ledger',
    description: 'Accounting style with a full grid and a pale green tint. Good for statements.',
    accent: 0x1E6B4F,
    layout: HeaderLayout.plain,
    look: TableLook.grid,
    font: ThemeFont.serif,
  ),
  ExportTheme(
    id: 'bold',
    name: 'Bold',
    description: 'Strong colour band and a heavy grid. Hard to miss.',
    accent: 0xC2410C,
    layout: HeaderLayout.band,
    look: TableLook.grid,
    font: ThemeFont.sans,
  ),
];

ExportTheme exportThemeById(String? id) {
  for (final t in exportThemes) {
    if (t.id == id) return t;
  }
  return exportThemes.first;
}

/// Accent colours to choose from, besides each theme's own.
const List<int> exportAccents = <int>[
  0x0E5A3A, // Garbigo green
  0x1B2A41, // navy
  0x3F4BC4, // indigo
  0x0F766E, // teal
  0x7C3AED, // violet
  0xBE123C, // crimson
  0xC2410C, // orange
  0xA16207, // gold
  0x475569, // slate
  0x111827, // black
];
