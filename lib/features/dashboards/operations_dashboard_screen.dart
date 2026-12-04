import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/workspace_config.dart';

/// The operations workspace. Sections live in WorkspaceConfig.operations().
class OperationsDashboardScreen extends StatefulWidget {
  const OperationsDashboardScreen({super.key});

  @override
  State<OperationsDashboardScreen> createState() => _OperationsDashboardScreenState();
}

class _OperationsDashboardScreenState extends State<OperationsDashboardScreen> {
  late final Workspace _workspace = WorkspaceConfig.operations();

  @override
  Widget build(BuildContext context) {
    return DashboardShell(
      roleLabel: 'Operations',
      destinations: _workspace.pages,
      menus: _workspace.menus,
      showWallet: false,
    );
  }
}
