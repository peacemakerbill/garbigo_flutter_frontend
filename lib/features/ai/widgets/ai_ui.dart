import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';
import 'package:material_ui/material_ui.dart';

/// Small pieces the whole Garbigo AI area shares, so the chat, the documents and the settings look like one thing.

/// Reads #RRGGBB (or RRGGBB). Anything else gives [fallback].
Color aiColor(String? hex, Color fallback) {
  if (hex == null) return fallback;
  var h = hex.trim();
  if (h.startsWith('#')) h = h.substring(1);
  if (h.length != 6) return fallback;
  final v = int.tryParse(h, radix: 16);
  if (v == null) return fallback;
  return Color(0xFF000000 | v);
}

/// The colour as #RRGGBB.
String aiHex(Color c) {
  String two(double channel) => (channel * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${two(c.r)}${two(c.g)}${two(c.b)}'.toUpperCase();
}

/// The assistant's round mark: a solid disc in the brand colour inside a soft ring. The Garbigo look is flat, so there is
/// no gradient.
class AiAvatar extends StatelessWidget {
  const AiAvatar({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.09),
      decoration: BoxDecoration(shape: BoxShape.circle, color: tint(p.primary, 0.16)),
      child: Container(
        decoration: BoxDecoration(shape: BoxShape.circle, color: p.primary),
        child: Icon(Icons.auto_awesome, size: size * 0.46, color: p.onPrimary),
      ),
    );
  }
}

/// A raised panel with the Garbigo corner radius.
class AiPanel extends StatelessWidget {
  const AiPanel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.accent});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(p.radius + 2),
        border: Border.all(color: accent == null ? p.outline : tint(accent!, 0.5)),
      ),
      child: child,
    );
  }
}

/// A small rounded label.
class AiPill extends StatelessWidget {
  const AiPill(this.text, {super.key, this.color, this.icon});

  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = color ?? p.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: tint(c, 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: c), const SizedBox(width: 4)],
          Text(text, style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// The icon and colour for a file type.
IconData aiFormatIcon(String ext) {
  switch (ext) {
    case 'pdf':
      return Icons.picture_as_pdf_outlined;
    case 'docx':
      return Icons.description_outlined;
    case 'xlsx':
    case 'csv':
      return Icons.table_chart_outlined;
    case 'html':
      return Icons.language;
    case 'json':
      return Icons.data_object;
    case 'md':
    case 'txt':
      return Icons.text_snippet_outlined;
    case 'png':
    case 'jpg':
    case 'svg':
      return Icons.image_outlined;
    default:
      return Icons.insert_drive_file_outlined;
  }
}

Color aiFormatColor(String ext, GarbigoPalette p) {
  switch (ext) {
    case 'pdf':
      return p.danger;
    case 'docx':
      return const Color(0xFF2B6CB0);
    case 'xlsx':
    case 'csv':
      return p.success;
    case 'png':
    case 'jpg':
    case 'svg':
      return p.tertiary;
    default:
      return p.secondary;
  }
}

/// The order file types are offered in.
const List<String> aiFormatOrder = ['pdf', 'docx', 'xlsx', 'csv', 'html', 'md', 'txt', 'json', 'png', 'jpg', 'svg'];

/// A small picture of a style: its paper, its title band in the accent colour, and its name.
class AiThemeTile extends StatelessWidget {
  const AiThemeTile({required this.theme, required this.selected, required this.onTap});

  final AiTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final accent = aiColor(theme.accent, p.primary);
    final paper = aiColor(theme.paper, Colors.white);
    final ink = theme.dark ? const Color(0xFFE5E7EB) : const Color(0xFF1F2430);
    return InkWell(
      borderRadius: BorderRadius.circular(p.radius),
      onTap: onTap,
      child: Container(
        width: 96,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(p.radius),
          border: Border.all(color: selected ? p.primary : p.outline, width: selected ? 2.5 : 1),
        ),
        child: Column(
          children: [
            Container(
              height: 62,
              decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(3), border: Border.all(color: p.outline)),
              padding: const EdgeInsets.all(5),
              child: Column(
                crossAxisAlignment: theme.layout == 'centered' ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                children: [
                  Container(
                    height: theme.layout == 'band' ? 14 : 5,
                    width: theme.layout == 'band' ? double.infinity : 40,
                    color: accent,
                  ),
                  const SizedBox(height: 5),
                  Container(height: 3, width: 54, color: tint(ink, 0.55)),
                  const SizedBox(height: 3),
                  Container(height: 3, width: 40, color: tint(ink, 0.3)),
                  const SizedBox(height: 4),
                  Container(height: 8, color: tint(accent, 0.28)),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              theme.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.textStrong, fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}
