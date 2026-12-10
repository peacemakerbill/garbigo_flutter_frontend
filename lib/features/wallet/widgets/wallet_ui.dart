import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// Rounded buttons in the same shape as the tab pills: 40 px tall with 14 px text. Pass it as `style:` to any button.
ButtonStyle compactButton(BuildContext context) {
  final p = context.palette;
  return ElevatedButton.styleFrom(
    minimumSize: const Size(0, 40),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
    shape: const StadiumBorder(),
    textStyle: TextStyle(fontFamily: p.bodyFont, fontWeight: FontWeight.w600, fontSize: 14),
    visualDensity: VisualDensity.compact,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

String formatMoney(double value, String currency) {
  final fixed = value.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0];
  final buffer = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    final remaining = whole.length - i;
    buffer.write(whole[i]);
    if (remaining > 1 && remaining % 3 == 1) buffer.write(',');
  }
  final sign = value < 0 ? '-' : '';
  return '$sign$currency ${buffer.toString()}.${parts[1]}';
}

String formatWhen(DateTime? value) {
  if (value == null) return '';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '${value.day} ${months[value.month - 1]} ${value.year}, $hour:$minute';
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final upper = status.toUpperCase();
    Color color;
    String label;
    switch (upper) {
      case 'SUCCESS':
      case 'COMPLETED':
        color = p.success;
        label = 'Completed';
        break;
      case 'FAILED':
      case 'CANCELLED':
        color = p.danger;
        label = upper == 'FAILED' ? 'Failed' : 'Cancelled';
        break;
      default:
        color = p.warning;
        label = 'Pending';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tint(color, 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: tint(color, 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class PanelTitle extends StatelessWidget {
  const PanelTitle({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: p.textStrong,
            fontFamily: p.displayFont,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: TextStyle(color: p.textMuted)),
        ],
      ],
    );
  }
}

class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
    this.tone,
  });

  final String message;
  final IconData icon;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = tone ?? p.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint(color, p.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular((p.radius * 0.6).clamp(2.0, 12.0).toDouble()),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: p.textStrong, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// One choice in a [GatewayPicker].
class GatewayOption {
  const GatewayOption({required this.id, required this.label, required this.icon});

  final String id;
  final String label;
  final IconData icon;
}

/// A row of small tiles, each with an icon over a short name, for picking a payment service. It shares the width
/// equally and wraps on a narrow screen.
class GatewayPicker extends StatelessWidget {
  const GatewayPicker({super.key, required this.options, required this.selected, required this.onChanged});

  final List<GatewayOption> options;
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final count = options.length;
        final fit = (constraints.maxWidth - gap * (count - 1)) / count;
        final width = fit < 96 ? ((constraints.maxWidth - gap * 2) / 3).floorToDouble() : fit.floorToDouble();
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final option in options)
              SizedBox(
                width: width,
                child: InkWell(
                  borderRadius: BorderRadius.circular((p.radius * 0.7).clamp(4.0, 14.0).toDouble()),
                  onTap: () => onChanged(option.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                    decoration: BoxDecoration(
                      color: option.id == selected ? tint(p.primary, 0.1) : Colors.transparent,
                      borderRadius: BorderRadius.circular((p.radius * 0.7).clamp(4.0, 14.0).toDouble()),
                      border: Border.all(
                        color: option.id == selected ? p.primary : p.outline,
                        width: option.id == selected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(option.icon, size: 20, color: option.id == selected ? p.primary : p.textMuted),
                        const SizedBox(height: 5),
                        Text(
                          option.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: option.id == selected ? p.textStrong : p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A small switch between two or three closely related choices, such as M-Pesa number and Pochi la Biashara.
class SegmentedPills extends StatelessWidget {
  const SegmentedPills({super.key, required this.labels, required this.selected, required this.onChanged});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => onChanged(i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: i == selected ? p.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: i == selected ? p.onPrimary : p.textMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A small caption above a group of fields.
class FieldGroupLabel extends StatelessWidget {
  const FieldGroupLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(color: p.textMuted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8),
      ),
    );
  }
}

/// The main action of a form. It sits at the right edge, a rounded pill 46 px high, instead of stretching across the whole panel.
class FormSubmit extends StatelessWidget {
  const FormSubmit({super.key, required this.label, required this.icon, required this.onPressed, this.busy = false});

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Align(
      alignment: Alignment.centerRight,
      child: ElevatedButton.icon(
        style: compactButton(context).merge(ElevatedButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
          textStyle: TextStyle(fontFamily: p.bodyFont, fontWeight: FontWeight.w700, fontSize: 14.5),
        )),
        onPressed: onPressed,
        icon: busy
            ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2, color: p.onPrimary))
            : Icon(icon, size: 17),
        label: Text(label),
      ),
    );
  }
}


/// Tells the person, before a Pochi la Biashara number is saved, that the number has to be a Pochi wallet already. The
/// single OK button carries on with the save. Returns when the person has read it.
Future<void> showPochiNotice(BuildContext context) {
  final p = context.palette;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(p.radius + 4)),
      icon: Icon(Icons.storefront_outlined, color: p.primary, size: 30),
      title: Text(
        'You need a Pochi la Biashara wallet',
        textAlign: TextAlign.center,
        style: TextStyle(color: p.textStrong, fontSize: 17, fontWeight: FontWeight.w700),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Text(
          'Pochi payouts only reach a number that already has a Pochi la Biashara wallet. If you do not have one yet, '
          'create it with Safaricom first, through the M-PESA menu or app or at a Safaricom shop. It is a separate wallet '
          'from your normal M-Pesa, and a payout to a number without it will fail.',
          textAlign: TextAlign.center,
          style: TextStyle(color: p.textMuted, fontSize: 13.5, height: 1.45),
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      actions: [
        ElevatedButton(
          style: compactButton(dialogContext).merge(ElevatedButton.styleFrom(minimumSize: const Size(120, 42))),
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// Asks before something is taken away, such as a linked number. True when the person confirms.
Future<bool> confirmRemoval(BuildContext context, {required String title, required String message, String action = 'Unlink'}) async {
  final p = context.palette;
  final answer = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(p.radius + 4)),
      title: Text(title, style: TextStyle(color: p.textStrong, fontSize: 17, fontWeight: FontWeight.w700)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Text(message, style: TextStyle(color: p.textMuted, fontSize: 13.5, height: 1.45)),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      actions: [
        TextButton(
          style: compactButton(dialogContext),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Keep it'),
        ),
        ElevatedButton(
          style: compactButton(dialogContext).merge(ElevatedButton.styleFrom(backgroundColor: p.danger, foregroundColor: p.onPrimary)),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(action),
        ),
      ],
    ),
  );
  return answer ?? false;
}
