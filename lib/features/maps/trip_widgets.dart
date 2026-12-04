import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/maps/geo_math.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:garbigo_frontend/features/maps/nav_launch.dart';
import 'package:material_ui/material_ui.dart';

/// Distance, time and arrival of a trip in one strip.
class TripSummary extends StatelessWidget {
  const TripSummary({super.key, required this.meters, required this.seconds, this.estimated = false, this.title});

  final int meters;
  final int seconds;
  final bool estimated;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget cell(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: p.textMuted, fontSize: 12)),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: p.textStrong,
                  fontFamily: p.displayFont,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(title!, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
          ),
        Row(
          children: [
            cell('Time', formatDuration(seconds)),
            cell('Distance', formatDistance(meters)),
            cell('Arrive', formatArrival(seconds)),
          ],
        ),
        if (estimated)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: p.warning),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Estimated along a straight line. Road routing was not available.',
                    style: TextStyle(color: p.textMuted, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The turn by turn list.
class StepList extends StatelessWidget {
  const StepList({super.key, required this.steps, this.currentIndex});

  final List<RouteStepInfo> steps;
  final int? currentIndex;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: i == currentIndex ? p.primarySoft : p.surfaceAlt,
              borderRadius: BorderRadius.circular(p.radius * 0.7),
            ),
            child: Row(
              children: [
                Icon(maneuverIcon(steps[i].maneuver), color: p.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(steps[i].instruction, style: TextStyle(color: p.textStrong, height: 1.3)),
                ),
                const SizedBox(width: 8),
                Text(formatDistance(steps[i].meters), style: TextStyle(color: p.textMuted, fontSize: 12)),
              ],
            ),
          ),
      ],
    );
  }
}

/// The card that sits at the bottom of a full screen map.
class MapSheet extends StatelessWidget {
  const MapSheet({super.key, required this.child, this.maxHeight = 320});

  final Widget child;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(p.radius * 1.3)),
        border: Border(top: BorderSide(color: p.outline)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: child,
        ),
      ),
    );
  }
}
