import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/workspace_config.dart';

/// The finance workspace. Sections live in WorkspaceConfig.finance().
class FinanceDashboardScreen extends StatefulWidget {
  const FinanceDashboardScreen({super.key});

  @override
  State<FinanceDashboardScreen> createState() => _FinanceDashboardScreenState();
}

class _FinanceDashboardScreenState extends State<FinanceDashboardScreen> {
  late final Workspace _workspace = WorkspaceConfig.finance();

  @override
  Widget build(BuildContext context) {
    return DashboardShell(
      roleLabel: 'Finance',
      destinations: _workspace.pages,
      menus: _workspace.menus,
      showWallet: false,
    );
  }
}
