import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/maps/collector_route_page.dart';
import 'package:material_ui/material_ui.dart';

/// The "Route today" section for collectors. The route itself is a full screen map, so this page explains it and opens it.
class CollectorRouteLauncher extends StatelessWidget {
  const CollectorRouteLauncher({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.alt_route, size: 36, color: p.primary),
              const SizedBox(height: 12),
              Text(
                'Your route for today',
                style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontWeight: FontWeight.w800, fontSize: 22),
              ),
              const SizedBox(height: 8),
              Text(
                'Garbigo puts your accepted and started jobs in the shortest order to visit them, draws the road, and gives you turn by turn '
                'navigation that follows your phone. It plans again if you leave the route. You can also hand the whole trip to Google Maps or Waze.',
                style: TextStyle(color: p.textMuted, height: 1.45),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const CollectorRoutePage()),
                ),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Open the route'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Before you set off', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final line in const [
                'Accept the jobs you will do today. Only accepted and started jobs are routed.',
                'Allow location access so the route starts from where you are.',
                'Keep the app open while you drive. Your client sees how far away you are.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check, size: 18, color: p.success),
                      const SizedBox(width: 8),
                      Expanded(child: Text(line, style: TextStyle(color: p.textMuted, height: 1.4))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
