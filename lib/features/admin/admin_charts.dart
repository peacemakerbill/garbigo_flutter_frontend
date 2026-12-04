import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// Charts for the admin screens, drawn by hand so the app needs no chart package. Everything is flat: solid colours,
/// hairline grid lines, no gradients and no shadows.

/// The largest value rounded up to a tidy number, so grid lines land on round figures.
double niceMax(double value) {
  if (value <= 0) return 1;
  final exponent = math.pow(10, (math.log(value) / math.ln10).floor()).toDouble();
  final fraction = value / exponent;
  final nice = fraction <= 1 ? 1 : fraction <= 2 ? 2 : fraction <= 5 ? 5 : 10;
  return nice * exponent;
}

/// 1200 becomes 1.2k, 2500000 becomes 2.5M.
String compact(num value) {
  final abs = value.abs();
  if (abs >= 1000000) return '${_trim(value / 1000000)}M';
  if (abs >= 1000) return '${_trim(value / 1000)}k';
  return _trim(value.toDouble());
}

String _trim(double v) {
  final fixed = v.abs() >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
}

String percentText(double? ratio) {
  if (ratio == null) return 'No data';
  return '${(ratio * 100).toStringAsFixed(ratio >= 0.995 || ratio == 0 ? 0 : 1)}%';
}

class ChartSeries {
  const ChartSeries(this.name, this.color, this.values);

  final String name;
  final Color color;
  final List<double> values;
}

class DonutSlice {
  const DonutSlice(this.label, this.value, this.color);

  final String label;
  final double value;
  final Color color;
}

// trend line

/// Lines over time with a readout that follows the pointer or finger.
class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.labels,
    required this.series,
    this.height = 230,
    this.format,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final double height;
  final String Function(double value)? format;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _hover;

  static const double _left = 40;
  static const double _bottom = 24;
  static const double _top = 8;

  void _track(double dx, double width) {
    final count = widget.labels.length;
    if (count == 0) return;
    final plot = width - _left - 6;
    final step = count == 1 ? 0.0 : plot / (count - 1);
    final raw = step == 0 ? 0 : ((dx - _left) / step).round();
    final index = raw.clamp(0, count - 1);
    if (index != _hover) setState(() => _hover = index);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final format = widget.format ?? (double v) => compact(v);
    final index = _hover;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 26,
          child: Wrap(
            spacing: 14,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (index != null && index < widget.labels.length)
                Text(
                  widget.labels[index],
                  style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              for (final s in widget.series)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(color: s.color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      index != null && index < s.values.length
                          ? '${s.name} ${format(s.values[index])}'
                          : s.name,
                      style: TextStyle(color: p.textMuted, fontSize: 12.5),
                    ),
                  ],
                ),
            ],
          ),
        ),
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, box) {
              return MouseRegion(
                onExit: (_) => setState(() => _hover = null),
                onHover: (e) => _track(e.localPosition.dx, box.maxWidth),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _track(d.localPosition.dx, box.maxWidth),
                  onHorizontalDragUpdate: (d) => _track(d.localPosition.dx, box.maxWidth),
                  child: CustomPaint(
                    size: Size(box.maxWidth, widget.height),
                    painter: _TrendPainter(
                      labels: widget.labels,
                      series: widget.series,
                      grid: p.outline,
                      text: p.textMuted,
                      guide: p.textMuted,
                      surface: p.surface,
                      hover: index,
                      format: format,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.labels,
    required this.series,
    required this.grid,
    required this.text,
    required this.guide,
    required this.surface,
    required this.hover,
    required this.format,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final Color grid;
  final Color text;
  final Color guide;
  final Color surface;
  final int? hover;
  final String Function(double) format;

  @override
  void paint(Canvas canvas, Size size) {
    const left = _TrendChartState._left;
    const bottom = _TrendChartState._bottom;
    const top = _TrendChartState._top;
    final plotW = size.width - left - 6;
    final plotH = size.height - top - bottom;
    if (plotW <= 0 || plotH <= 0 || labels.isEmpty) return;

    var maxValue = 0.0;
    for (final s in series) {
      for (final v in s.values) {
        if (v > maxValue) maxValue = v;
      }
    }
    final top4 = niceMax(maxValue);

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = top + plotH - plotH * i / 4;
      canvas.drawLine(Offset(left, y), Offset(size.width - 6, y), gridPaint);
      _label(canvas, format(top4 * i / 4), Offset(left - 6, y), alignRight: true);
    }

    final count = labels.length;
    double xAt(int i) => count == 1 ? left + plotW / 2 : left + plotW * i / (count - 1);
    double yAt(double v) => top + plotH - plotH * (v / top4).clamp(0.0, 1.0);

    // Date labels: first, last and a few in between.
    final every = math.max(1, (count / 6).ceil());
    for (var i = 0; i < count; i += every) {
      _label(canvas, labels[i], Offset(xAt(i), size.height - 6), center: true);
    }
    if ((count - 1) % every != 0 && count > 1) {
      _label(canvas, labels[count - 1], Offset(xAt(count - 1), size.height - 6), center: true);
    }

    if (hover != null && hover! < count) {
      final x = xAt(hover!);
      canvas.drawLine(
        Offset(x, top),
        Offset(x, top + plotH),
        Paint()
          ..color = guide.withValues(alpha: 0.5)
          ..strokeWidth = 1,
      );
    }

    for (final s in series) {
      final path = Path();
      var started = false;
      for (var i = 0; i < s.values.length && i < count; i++) {
        final point = Offset(xAt(i), yAt(s.values[i]));
        if (!started) {
          path.moveTo(point.dx, point.dy);
          started = true;
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
      if (hover != null && hover! < s.values.length) {
        final point = Offset(xAt(hover!), yAt(s.values[hover!]));
        canvas.drawCircle(point, 5.5, Paint()..color = surface);
        canvas.drawCircle(
          point,
          4,
          Paint()
            ..color = s.color
            ..style = PaintingStyle.fill,
        );
      } else if (count <= 14) {
        for (var i = 0; i < s.values.length && i < count; i++) {
          canvas.drawCircle(Offset(xAt(i), yAt(s.values[i])), 2.4, Paint()..color = s.color);
        }
      }
    }
  }

  void _label(Canvas canvas, String value, Offset at, {bool alignRight = false, bool center = false}) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: TextStyle(color: text, fontSize: 10.5)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    var dx = at.dx;
    if (alignRight) dx -= painter.width;
    if (center) dx -= painter.width / 2;
    painter.paint(canvas, Offset(dx, at.dy - painter.height / 2));
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.hover != hover || old.series != series || old.labels != labels || old.grid != grid || old.text != text;
}

// columns

/// Vertical bars with a label under each. The tallest bar can be marked.
class ColumnChart extends StatefulWidget {
  const ColumnChart({
    super.key,
    required this.labels,
    required this.values,
    required this.color,
    this.height = 150,
    this.showEvery = 1,
    this.format,
    this.unit = '',
  });

  final List<String> labels;
  final List<double> values;
  final Color color;
  final double height;

  /// Show a label under every n th bar, so 24 hours stay readable.
  final int showEvery;
  final String Function(double value)? format;

  /// Word after the number in the readout, for example "requests".
  final String unit;

  @override
  State<ColumnChart> createState() => _ColumnChartState();
}

class _ColumnChartState extends State<ColumnChart> {
  int? _hover;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final format = widget.format ?? (double v) => compact(v);
    final maxValue = widget.values.fold<double>(0, (m, v) => v > m ? v : m);
    var peak = -1;
    for (var i = 0; i < widget.values.length; i++) {
      if (widget.values[i] > 0 && (peak < 0 || widget.values[i] > widget.values[peak])) peak = i;
    }
    final shown = _hover ?? (peak >= 0 ? peak : null);
    final readout = shown == null || shown >= widget.labels.length
        ? 'No data yet'
        : '${widget.labels[shown]}: ${format(widget.values[shown])}${widget.unit.isEmpty ? '' : ' ${widget.unit}'}'
            '${_hover == null ? ' (busiest)' : ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(readout, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < widget.values.length; i++)
                Expanded(
                  child: MouseRegion(
                    onEnter: (_) => setState(() => _hover = i),
                    onExit: (_) => setState(() => _hover = null),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _hover = _hover == i ? null : i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                begin: 0,
                                end: maxValue <= 0 ? 0 : widget.values[i] / maxValue,
                              ),
                              duration: const Duration(milliseconds: 600),
                              curve: Curves.easeOutCubic,
                              builder: (context, ratio, _) => Container(
                                height: 2 + ratio * (widget.height - 22),
                                decoration: BoxDecoration(
                                  color: shown == i ? widget.color : tint(widget.color, 0.55),
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              height: 14,
                              child: i % widget.showEvery == 0 && i < widget.labels.length
                                  ? Text(
                                      widget.labels[i],
                                      maxLines: 1,
                                      overflow: TextOverflow.clip,
                                      softWrap: false,
                                      style: TextStyle(color: p.textMuted, fontSize: 9.5),
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// donut

class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.slices,
    required this.centerValue,
    required this.centerLabel,
    this.size = 150,
  });

  final List<DonutSlice> slices;
  final String centerValue;
  final String centerLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final total = slices.fold<double>(0, (sum, s) => sum + s.value);
    final ring = SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _DonutPainter(slices: slices, track: p.outline),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                centerValue,
                style: TextStyle(
                  color: p.textStrong,
                  fontFamily: p.displayFont,
                  fontSize: size * 0.17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(centerLabel, style: TextStyle(color: p.textMuted, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in slices)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: s.color, borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(width: 8),
                Text(s.label, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                const SizedBox(width: 8),
                Text(
                  '${s.value.toStringAsFixed(0)}'
                  '${total > 0 ? '  ${(s.value / total * 100).toStringAsFixed(0)}%' : ''}',
                  style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ],
            ),
          ),
      ],
    );
    return Wrap(
      spacing: 22,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [ring, legend],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.slices, required this.track});

  final List<DonutSlice> slices;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.15;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    final total = slices.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) return;
    var start = -math.pi / 2;
    const gap = 0.025;
    for (final s in slices) {
      if (s.value <= 0) continue;
      final sweep = s.value / total * math.pi * 2;
      final drawn = slices.where((x) => x.value > 0).length > 1 ? math.max(0.0, sweep - gap) : sweep;
      canvas.drawArc(
        rect,
        start + (sweep - drawn) / 2,
        drawn,
        false,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.slices != slices || old.track != track;
}

// small bits

/// A thin line chart without axes, for the trend inside a tile.
class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, required this.color, this.height = 34});

  final List<double> values;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _SparkPainter(values, color)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final maxValue = values.fold<double>(0, (m, v) => v > m ? v : m);
    final scale = maxValue <= 0 ? 1.0 : maxValue;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - 3 - (size.height - 6) * (values[i] / scale);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.values != values || old.color != color;
}

/// The change since the period before: an up or down icon and a percentage. For figures where lower is better
/// (cancellations, disputes) pass [lowerIsBetter] so a fall is shown as good news.
class DeltaBadge extends StatelessWidget {
  const DeltaBadge({
    super.key,
    required this.current,
    required this.previous,
    this.lowerIsBetter = false,
    this.points = false,
  });

  final double? current;
  final double? previous;
  final bool lowerIsBetter;

  /// Show the difference in percentage points instead of a relative change, for rates.
  final bool points;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (current == null || previous == null) {
      return Text('No earlier period', style: TextStyle(color: p.textMuted, fontSize: 11.5));
    }
    final diff = current! - previous!;
    if (diff.abs() < 1e-9) {
      return Text('No change', style: TextStyle(color: p.textMuted, fontSize: 11.5));
    }
    final String text;
    if (points) {
      text = '${(diff.abs() * 100).toStringAsFixed(1)} pts';
    } else if (previous == 0) {
      text = 'New';
    } else {
      text = '${(diff.abs() / previous!.abs() * 100).toStringAsFixed(0)}%';
    }
    final up = diff > 0;
    final good = lowerIsBetter ? !up : up;
    final color = good ? p.success : p.danger;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(up ? Icons.trending_up : Icons.trending_down, size: 15, color: color),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
        const SizedBox(width: 4),
        Text('vs before', style: TextStyle(color: p.textMuted, fontSize: 11.5)),
      ],
    );
  }
}

/// One horizontal bar split into coloured parts.
class StackedBar extends StatelessWidget {
  const StackedBar({super.key, required this.parts, this.height = 12});

  final List<DonutSlice> parts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final total = parts.fold<double>(0, (sum, s) => sum + s.value);
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: height,
        child: total <= 0
            ? ColoredBox(color: p.outline)
            : Row(
                children: [
                  for (final s in parts)
                    if (s.value > 0)
                      Expanded(
                        flex: math.max(1, (s.value / total * 1000).round()),
                        child: ColoredBox(color: s.color),
                      ),
                ],
              ),
      ),
    );
  }
}

/// Coloured dot plus text, for legends and status lines.
class Dot extends StatelessWidget {
  const Dot({super.key, required this.color, this.size = 10});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
