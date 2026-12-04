import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/workspace_config.dart';

/// The support workspace. Sections live in WorkspaceConfig.support().
class SupportDashboardScreen extends StatefulWidget {
  const SupportDashboardScreen({super.key});

  @override
  State<SupportDashboardScreen> createState() => _SupportDashboardScreenState();
}

class _SupportDashboardScreenState extends State<SupportDashboardScreen> {
  late final Workspace _workspace = WorkspaceConfig.support();

  @override
  Widget build(BuildContext context) {
    return DashboardShell(
      roleLabel: 'Support',
      destinations: _workspace.pages,
      menus: _workspace.menus,
      showWallet: false,
    );
  }
}
