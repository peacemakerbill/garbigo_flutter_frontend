import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_state.dart';
import 'package:garbigo_frontend/features/workspace/widgets/shell_navigation.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the one to one chat with [userId], creating it when it does not exist yet, and takes the person to the Messenger
/// section of their dashboard with that conversation open. It works from any page, including profiles.
Future<void> openChatWith(BuildContext context, WidgetRef ref, {required String userId, String? title}) async {
  if (userId.isEmpty) return;
  // Everything that needs the page's state is taken now, because the page may close while the chat is being opened.
  final api = ref.read(messengerApiProvider);
  final open = ref.read(openChatProvider.notifier);
  final info = ref.read(chatInfoOpenProvider.notifier);
  final request = ref.read(shellRequestProvider.notifier);
  final chats = ref.read(chatsProvider.notifier);
  final router = GoRouter.of(context);
  try {
    final chatId = await api.openPrivate(userId);
    open.state = OpenChat(id: chatId, title: title ?? 'Chat', otherUserId: userId);
    info.state = false;
    request.state = 'Messenger';
    chats.load(quiet: true);
    final path = router.routeInformationProvider.value.uri.path;
    final inDashboard = path.startsWith('/dashboard/') || path == '/admin/dashboard';
    if (!inDashboard) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/');
      }
    }
  } catch (e) {
    Toaster.error(describeServiceError(e));
  }
}
