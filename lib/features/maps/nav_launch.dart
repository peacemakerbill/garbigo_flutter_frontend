import 'package:flutter/foundation.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Deep links built on the phone, used when the server has not sent any (for example while offline).
NavLinks linksTo(LatLng to, {LatLng? from, String mode = 'driving'}) {
  final m = switch (mode) {
    'walking' => 'walking',
    'bicycling' => 'bicycling',
    'transit' => 'transit',
    _ => 'driving',
  };
  final dest = '${to.latitude},${to.longitude}';
  final origin = from == null ? '' : '&origin=${from.latitude},${from.longitude}';
  return NavLinks(
    google: 'https://www.google.com/maps/dir/?api=1&destination=$dest$origin&travelmode=$m',
    waze: 'https://waze.com/ul?ll=$dest&navigate=yes',
    apple: 'https://maps.apple.com/?daddr=$dest&dirflg=${m == 'walking' ? 'w' : m == 'transit' ? 'r' : 'd'}',
    geo: 'geo:$dest?q=$dest',
  );
}

Future<bool> openLink(String? url) async {
  if (url == null || url.isEmpty) return false;
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// A row of buttons that hand a trip to Google Maps, Waze or Apple Maps.
class NavButtons extends StatelessWidget {
  const NavButtons({super.key, required this.links});

  final NavLinks links;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final apple = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    Future<void> go(String? url) async {
      if (!await openLink(url)) {
        Helpers.showToast('Could not open the maps app.', isError: true);
      }
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (links.google != null)
          FilledButton.icon(
            onPressed: () => go(links.google),
            icon: const Icon(Icons.navigation_outlined, size: 18),
            label: const Text('Google Maps'),
          ),
        if (links.waze != null)
          OutlinedButton.icon(
            onPressed: () => go(links.waze),
            icon: Icon(Icons.alt_route, size: 18, color: p.primary),
            label: const Text('Waze'),
          ),
        if (apple && links.apple != null)
          OutlinedButton.icon(
            onPressed: () => go(links.apple),
            icon: Icon(Icons.map_outlined, size: 18, color: p.primary),
            label: const Text('Apple Maps'),
          ),
      ],
    );
  }
}

/// Icon for a maneuver word such as "turn-left" sent by the maps service.
IconData maneuverIcon(String maneuver) {
  final m = maneuver.toLowerCase();
  if (m.contains('uturn')) return Icons.u_turn_left;
  if (m.contains('roundabout')) return Icons.roundabout_left;
  if (m.contains('sharp-left') || m.contains('sharp_left')) return Icons.turn_sharp_left;
  if (m.contains('sharp-right') || m.contains('sharp_right')) return Icons.turn_sharp_right;
  if (m.contains('slight-left') || m.contains('slight_left')) return Icons.turn_slight_left;
  if (m.contains('slight-right') || m.contains('slight_right')) return Icons.turn_slight_right;
  if (m.contains('left')) return Icons.turn_left;
  if (m.contains('right')) return Icons.turn_right;
  if (m.contains('merge')) return Icons.merge;
  if (m.contains('ramp') || m.contains('fork')) return Icons.fork_right;
  if (m.contains('arrive') || m.contains('destination')) return Icons.flag_outlined;
  return Icons.straight;
}
