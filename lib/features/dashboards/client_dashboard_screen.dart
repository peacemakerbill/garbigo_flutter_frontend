import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/workspace_config.dart';

/// The client workspace. Sections live in WorkspaceConfig.client().
class ClientDashboardScreen extends StatefulWidget {
  const ClientDashboardScreen({super.key});

  @override
  State<ClientDashboardScreen> createState() => _ClientDashboardScreenState();
}

class _ClientDashboardScreenState extends State<ClientDashboardScreen> {
  late final List<ShellDestination> _destinations = WorkspaceConfig.client();

  @override
  Widget build(BuildContext context) {
    return DashboardShell(
      roleLabel: 'Client',
      destinations: _destinations,
    );
  }
}
