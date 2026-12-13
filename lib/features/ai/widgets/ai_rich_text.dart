import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the assistant's words with the little formatting it uses: **bold**, `code`, bullet lists and numbered lists.
/// Links are underlined here and offered as buttons under the message, so the text stays selectable.
class AiRichText extends StatelessWidget {
  const AiRichText(this.text, {super.key, required this.color, this.size = 14.5});

  final String text;
  final Color color;
  final double size;

  static final RegExp _inline = RegExp(r'(\*\*[^*\n]+\*\*|`[^`\n]+`|https?://[^\s)\]]+)');
  static final RegExp _bullet = RegExp(r'^\s*[-*•]\s+');
  static final RegExp _number = RegExp(r'^\s*(\d{1,2})[.)]\s+');

  /// Every web address in the text, in order, without repeats.
  static List<String> linksIn(String text) {
    final found = <String>[];
    for (final m in RegExp(r'https?://[^\s)\]]+').allMatches(text)) {
      final link = m.group(0)!.replaceAll(RegExp(r'[.,;:!?]+$'), '');
      if (!found.contains(link)) found.add(link);
    }
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final base = TextStyle(color: color, fontSize: size, height: 1.5, fontFamily: p.bodyFont);
    final spans = <InlineSpan>[];
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];
      final bullet = _bullet.firstMatch(line);
      final number = _number.firstMatch(line);
      if (bullet != null) {
        spans.add(TextSpan(text: '•  ', style: base.copyWith(fontWeight: FontWeight.w700)));
        line = line.substring(bullet.end);
      } else if (number != null) {
        spans.add(TextSpan(text: '${number.group(1)}.  ', style: base.copyWith(fontWeight: FontWeight.w700)));
        line = line.substring(number.end);
      }
      spans.addAll(_styled(line, base, p));
      if (i < lines.length - 1) spans.add(const TextSpan(text: '\n'));
    }
    return SelectableText.rich(TextSpan(style: base, children: spans));
  }

  List<InlineSpan> _styled(String line, TextStyle base, GarbigoPalette p) {
    final out = <InlineSpan>[];
    var last = 0;
    for (final m in _inline.allMatches(line)) {
      if (m.start > last) out.add(TextSpan(text: line.substring(last, m.start)));
      final token = m.group(0)!;
      if (token.startsWith('**')) {
        out.add(TextSpan(text: token.substring(2, token.length - 2), style: const TextStyle(fontWeight: FontWeight.w700)));
      } else if (token.startsWith('`')) {
        out.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: TextStyle(fontFamily: 'monospace', backgroundColor: tint(p.primary, 0.12)),
        ));
      } else {
        out.add(TextSpan(
          text: token,
          style: TextStyle(color: base.color, decoration: TextDecoration.underline),
        ));
      }
      last = m.end;
    }
    if (last < line.length) out.add(TextSpan(text: line.substring(last)));
    return out;
  }
}
