import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/workspace_config.dart';

/// The administrator workspace. Sections live in WorkspaceConfig.admin().
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late final List<ShellDestination> _destinations = WorkspaceConfig.admin();

  @override
  Widget build(BuildContext context) {
    return DashboardShell(
      roleLabel: 'Administrator',
      destinations: _destinations,
    );
  }
}
