import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_mark.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart'
    show formatMoney, formatWhen;

export 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart'
    show formatMoney, formatWhen, PanelTitle, InfoBanner;

final RegExp _isoPattern = RegExp(r'^\d{4}-\d{2}-\d{2}T');

/// Human text for any value that comes back from the services.
String displayValue(dynamic value) {
  if (value == null) return '';
  if (value is String) {
    if (_isoPattern.hasMatch(value)) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return formatWhen(parsed.toLocal());
    }
    return value;
  }
  if (value is num) {
    if (value is double && value == value.roundToDouble()) {
      return value.toStringAsFixed(0);
    }
    return value is double ? value.toStringAsFixed(2) : value.toString();
  }
  if (value is Map) {
    final parts = <String>[
      for (final key in const ['locationName', 'address', 'city'])
        if ((value[key] ?? '').toString().trim().isNotEmpty)
          value[key].toString(),
    ];
    if (parts.isNotEmpty) return parts.join(', ');
    return value.entries.map((e) => '${e.key}: ${e.value}').join(', ');
  }
  if (value is List) return value.map(displayValue).join(', ');
  return value.toString();
}

String prettyEnum(String raw) {
  if (raw.isEmpty) return raw;
  final words = raw.toLowerCase().split('_');
  return words
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

double asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

int asInt(dynamic value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

Color toneForStatus(BuildContext context, String status) {
  final p = context.palette;
  switch (status.toUpperCase()) {
    case 'COMPLETED':
    case 'PAID':
    case 'SUCCESS':
    case 'RESOLVED':
    case 'ACTIVE':
    case 'APPROVED':
    case 'CONFIRMED':
      return p.success;
    case 'CANCELLED':
    case 'FAILED':
    case 'REJECTED':
    case 'DISPUTED':
    case 'FROZEN':
    case 'REFUNDED':
      return p.danger;
    case 'IN_PROGRESS':
    case 'ACCEPTED':
    case 'ASSIGNED':
    case 'IN_REVIEW':
      return p.secondary;
    default:
      return p.warning;
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status, this.label});

  final String status;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final color = toneForStatus(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: tint(color, 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: tint(color, 0.45)),
      ),
      child: Text(
        label ?? prettyEnum(status),
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon = Icons.insights_outlined,
    this.caption,
    this.tone,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? caption;
  final Color? tone;

  /// Makes the tile open something, such as the list behind the number.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = tone ?? p.primary;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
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
                const SizedBox(height: 8),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textStrong,
                    fontFamily: p.displayFont,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    height: 1.1,
                  ),
                ),
                if (caption != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      caption!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textMuted, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tint(color, 0.14),
              borderRadius: BorderRadius.circular((p.radius * 0.5).clamp(2.0, 10.0).toDouble()),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
        ],
      ),
    );
  }
}

/// Lays children out in as many equal columns as fit. With [equalHeight] every card in a row is as tall as the tallest, so
/// the rows line up. Use it for cards made of plain text and icons. A card that holds a chart or another widget that sizes
/// itself from its space should keep the default.
class AdaptiveGrid extends StatelessWidget {
  const AdaptiveGrid({
    super.key,
    required this.children,
    this.minTileWidth = 240,
    this.spacing = 12,
    this.equalHeight = false,
  });

  final List<Widget> children;
  final double minTileWidth;
  final double spacing;
  final bool equalHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = (width / minTileWidth).floor().clamp(1, 6);
        if (equalHeight) {
          final rows = <Widget>[];
          for (var start = 0; start < children.length; start += columns) {
            final end = start + columns > children.length ? children.length : start + columns;
            final slice = children.sublist(start, end);
            rows.add(
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < columns; i++) ...[
                      if (i > 0) SizedBox(width: spacing),
                      Expanded(child: i < slice.length ? slice[i] : const SizedBox.shrink()),
                    ],
                  ],
                ),
              ),
            );
            if (end < children.length) rows.add(SizedBox(height: spacing));
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
        }
        final tileWidth = (width - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: tileWidth, child: child),
          ],
        );
      },
    );
  }
}

class EmptyPane extends StatelessWidget {
  const EmptyPane({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
  });

  final String title;
  final String? message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 46, color: tint(p.primary, 0.7)),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.textStrong,
                fontFamily: p.displayFont,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorPane extends StatelessWidget {
  const ErrorPane({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 44, color: p.danger),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textStrong, height: 1.4),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class LoadingPane extends StatelessWidget {
  const LoadingPane({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(48),
      child: Center(child: GarbigoLoader(size: 64)),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: p.textStrong,
                fontFamily: p.displayFont,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// A horizontal bar for one labelled number, used by the small charts.
class BarRow extends StatelessWidget {
  const BarRow({
    super.key,
    required this.label,
    required this.value,
    required this.maxValue,
    this.trailing,
    this.color,
  });

  final String label;
  final double value;
  final double maxValue;
  final String? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = color ?? p.primary;
    final ratio = maxValue <= 0 ? 0.0 : (value / maxValue).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.textMuted, fontSize: 12.5),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: ratio),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, animated, _) => LinearProgressIndicator(
                  value: animated,
                  minHeight: 10,
                  backgroundColor: tint(tone, 0.14),
                  valueColor: AlwaysStoppedAnimation<Color>(tone),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 64,
            child: Text(
              trailing ?? value.toStringAsFixed(0),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: p.textStrong,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String money(dynamic value, [String currency = 'USD']) =>
    formatMoney(asDouble(value), currency);
