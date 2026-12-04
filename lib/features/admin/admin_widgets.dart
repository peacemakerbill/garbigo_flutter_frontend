import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/admin_charts.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// A number with its change, and optionally a small trend line under it.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.tone,
    this.footer,
    this.caption,
    this.spark,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? tone;
  final Widget? footer;
  final String? caption;
  final List<double>? spark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = tone ?? p.primary;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: tint(color, 0.14),
                  borderRadius: BorderRadius.circular((p.radius * 0.5).clamp(2.0, 10.0).toDouble()),
                ),
                child: Icon(icon, color: color, size: 17),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.textStrong,
              fontFamily: p.displayFont,
              fontSize: 27,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
              height: 1.1,
            ),
          ),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                caption!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.textMuted, fontSize: 12),
              ),
            ),
          if (spark != null && spark!.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Sparkline(values: spark!, color: color),
            ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: footer,
            ),
        ],
      ),
    );
  }
}

/// A titled card that holds a chart or a list.
class ChartPanel extends StatelessWidget {
  const ChartPanel({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: p.textStrong,
                        fontFamily: p.displayFont,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(subtitle!, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                      ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Picks how many days a report covers.
class RangeBar extends StatelessWidget {
  const RangeBar({
    super.key,
    required this.days,
    required this.onChanged,
    this.options = const [7, 30, 90, 180, 365],
  });

  final int days;
  final List<int> options;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Last', style: TextStyle(color: p.textMuted, fontSize: 13)),
        for (final option in options)
          ChoiceChip(
            label: Text(option == 365 ? '1 year' : '$option days'),
            selected: option == days,
            onSelected: (_) => onChanged(option),
            selectedColor: p.primarySoft,
            backgroundColor: p.surface,
            side: BorderSide(color: option == days ? p.primary : p.outline),
            labelStyle: TextStyle(
              color: option == days ? p.primary : p.textMuted,
              fontWeight: option == days ? FontWeight.w700 : FontWeight.w500,
            ),
            showCheckmark: false,
          ),
      ],
    );
  }
}

/// A label on the left, a value on the right.
class FactRow extends StatelessWidget {
  const FactRow({super.key, required this.label, required this.value, this.tone});

  final String label;
  final String value;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(color: p.textMuted, fontSize: 13))),
          Text(
            value,
            style: TextStyle(color: tone ?? p.textStrong, fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// A small coloured label.
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: tint(color, 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: tint(color, 0.45)),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }
}

Color severityColor(BuildContext context, String severity) {
  final p = context.palette;
  switch (severity) {
    case 'danger':
      return p.danger;
    case 'warning':
      return p.warning;
    default:
      return p.secondary;
  }
}

/// One row of "needs a person": a count, what it is, and where to go.
class AttentionRow extends StatelessWidget {
  const AttentionRow({
    super.key,
    required this.label,
    required this.hint,
    required this.count,
    required this.severity,
    this.onTap,
  });

  final String label;
  final String hint;
  final int count;
  final String severity;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = severityColor(context, severity);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 38),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: tint(color, 0.14),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: tint(color, 0.45)),
              ),
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  Text(hint, style: TextStyle(color: p.textMuted, fontSize: 12)),
                ],
              ),
            ),
            if (onTap != null) Icon(Icons.chevron_right, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}

/// A line that says everything is fine.
class AllClear extends StatelessWidget {
  const AllClear(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, color: p.success),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: TextStyle(color: p.textStrong))),
        ],
      ),
    );
  }
}

/// Wraps panels so two sit side by side on a wide screen and stack on a narrow one.
class PanelRow extends StatelessWidget {
  const PanelRow({super.key, required this.children, this.minWidth = 420});

  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return AdaptiveGrid(minTileWidth: minWidth, spacing: 14, children: children);
  }
}
