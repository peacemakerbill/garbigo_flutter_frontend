import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/maps/garbigo_map.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:garbigo_frontend/features/maps/nav_launch.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:material_ui/material_ui.dart';

/// A shared place inside a chat: a small map, the place name and a button that opens it in Maps. A live location shows
/// when it was last updated and moves as new points arrive.
class LocationBubble extends StatelessWidget {
  const LocationBubble({super.key, required this.location, this.mine = false});

  final SharedLocation location;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final live = location.live && location.active;
    final title = location.label.isNotEmpty ? location.label : (live ? 'Live location' : 'Shared location');
    return SizedBox(
      width: 250,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(p.radius * 0.7),
            child: SizedBox(
              height: 130,
              child: IgnorePointer(
                child: GarbigoMap(
                  key: ValueKey('${location.point.latitude},${location.point.longitude}'),
                  center: location.point,
                  zoom: 15,
                  showMyLocation: false,
                  lite: true,
                  markers: [
                    MapMarker(
                      id: 'shared',
                      point: location.point,
                      label: title,
                      kind: live ? MarkerKind.collector : MarkerKind.destination,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (live)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(color: p.success, shape: BoxShape.circle),
                ),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (location.address.isNotEmpty)
            Text(location.address, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textMuted, fontSize: 12)),
          if (location.live)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                live
                    ? 'Live, ${_left(location.secondsLeft)} left'
                    : 'Live location ended',
                style: TextStyle(color: live ? p.success : p.textMuted, fontSize: 12),
              ),
            ),
          const SizedBox(height: 6),
          TextButton.icon(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
            onPressed: () => openLink(linksTo(location.point).google),
            icon: Icon(Icons.directions, size: 18, color: p.primary),
            label: Text('Get directions', style: TextStyle(color: p.primary)),
          ),
        ],
      ),
    );
  }

  static String _left(int? seconds) {
    if (seconds == null) return '';
    final m = (seconds / 60).ceil();
    if (m < 60) return '$m min';
    return '${m ~/ 60} h ${m % 60} min';
  }
}
