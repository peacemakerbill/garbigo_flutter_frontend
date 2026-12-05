import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/features/social/screens/other_user_profile_screen.dart';
import 'package:garbigo_frontend/features/wallet/screens/wallet_screen.dart';
import 'package:garbigo_frontend/features/workspace/widgets/shell_navigation.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a person's profile.
///
/// Inside a dashboard it opens in the content area, so the side menu or the bottom bar stays on screen and the back
/// arrow returns to where the person was. Outside a dashboard it opens as a page of its own. Pass [router] when the
/// call happens after a dialog was closed, because the dialog's context can no longer be used by then.
void openProfile(BuildContext context, String userId, {GoRouter? router}) {
  if (userId.isEmpty) return;
  final stack = ShellNavigator.state;
  if (stack != null) {
    stack.push(MaterialPageRoute<void>(builder: (_) => OtherUserProfileScreen(userId: userId)));
    return;
  }
  (router ?? GoRouter.of(context)).push('/profile/$userId');
}

/// Opens the wallet the same way: in the content area of a dashboard, or on its own page when there is no dashboard.
void openWallet(BuildContext context, {GoRouter? router}) {
  final stack = ShellNavigator.state;
  if (stack != null) {
    stack.push(MaterialPageRoute<void>(builder: (_) => const WalletScreen(embedded: true)));
    return;
  }
  (router ?? GoRouter.of(context)).push('/wallet');
}
