import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_studio_provider.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_settings_editor.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_ui.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the person's own assistant settings.
void openAiSettings(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AiSettingsScreen()));
}

/// How the assistant works for this person, and how the documents and emails it makes look. Saved on the service, so
/// the same settings follow the person to every device.
class AiSettingsScreen extends ConsumerWidget {
  const AiSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final state = ref.watch(aiStudioProvider);
    final notifier = ref.read(aiStudioProvider.notifier);
    final view = state.view;

    Widget body;
    if (state.loading && view == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (view == null) {
      body = ErrorPane(message: state.error ?? 'The settings could not be loaded.', onRetry: notifier.load);
    } else {
      body = AiSettingsEditor(
        view: view,
        saving: state.saving,
        onSave: notifier.save,
        onResetAll: notifier.reset,
        resetLabel: 'Reset my settings',
        resetWarning: 'Your document style, email style and chat options go back to the defaults.',
        header: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: AiPanel(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AiAvatar(size: 38),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Make the assistant yours',
                        style: TextStyle(color: p.textStrong, fontSize: 16, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pick how your documents and emails look, and how the assistant talks to you. You can also say it in the chat, '
                        'for example "always use the ledger style for my reports".',
                        style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.45),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: const Text('Assistant settings'),
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(child: body),
    );
  }
}
