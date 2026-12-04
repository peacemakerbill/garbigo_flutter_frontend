import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/appearance_panel.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// Appearance as a page of its own under Account: theme, font and menu style, all in one place.
class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: const [
        Panel(
          padding: EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionLabel('Appearance'),
              SizedBox(height: 4),
              AppearancePanel(),
            ],
          ),
        ),
      ],
    );
  }
}
