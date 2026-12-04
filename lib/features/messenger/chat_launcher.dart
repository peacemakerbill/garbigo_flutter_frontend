import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/messenger/chat_thread_page.dart';
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the one to one chat with [userId], creating it when it does not exist yet.
Future<void> openChatWith(BuildContext context, WidgetRef ref, {required String userId, String? title}) async {
  if (userId.isEmpty) return;
  try {
    final chatId = await ref.read(messengerApiProvider).openPrivate(userId);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ChatThreadPage(chatId: chatId, title: title ?? 'Chat')),
    );
  } catch (e) {
    Helpers.showToast(describeServiceError(e), isError: true);
  }
}
