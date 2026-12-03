import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/workspace_config.dart';

/// The collector workspace. Sections live in WorkspaceConfig.collector().
class CollectorDashboardScreen extends StatefulWidget {
  const CollectorDashboardScreen({super.key});

  @override
  State<CollectorDashboardScreen> createState() => _CollectorDashboardScreenState();
}

class _CollectorDashboardScreenState extends State<CollectorDashboardScreen> {
  late final List<ShellDestination> _destinations = WorkspaceConfig.collector();

  @override
  Widget build(BuildContext context) {
    return DashboardShell(
      roleLabel: 'Collector',
      destinations: _destinations,
    );
  }
}
