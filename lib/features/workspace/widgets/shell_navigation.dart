import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Any page can ask the dashboard to open a section by its label, for example "Messenger". The dashboard clears the
/// request once it has opened the section. When the person is on a page outside the dashboard, such as a profile,
/// the request waits until the dashboard is on screen again.
final shellRequestProvider = StateProvider<String?>((ref) => null);

/// The stack of pages that sit inside the dashboard, between the top bar and the bottom bar (or beside the side menu).
///
/// A page opened on this stack, such as a person's profile, a list behind a card or a map, appears in the content area
/// with the menus still on screen and a back arrow to return. Dialogs are different: they float above everything and
/// are opened the usual way with showDialog.
///
/// The dashboard that is on screen registers its stack here. Code that cannot reach it through BuildContext, for
/// example a button inside a dialog, still opens pages in the right place. [state] is null when no dashboard is on
/// screen, and callers then fall back to a route of the whole app.
class ShellNavigator {
  ShellNavigator._();

  static GlobalKey<NavigatorState>? _key;

  /// The dashboard's page stack, or null when there is none.
  static NavigatorState? get state => _key?.currentState;

  static void attach(GlobalKey<NavigatorState> key) => _key = key;

  /// Only the dashboard that registered [key] can remove it, so an old dashboard leaving does not unregister a new one.
  static void detach(GlobalKey<NavigatorState> key) {
    if (identical(_key, key)) _key = null;
  }

  /// Goes back to the section itself, closing every page opened on top of it.
  static void closeAll() => state?.popUntil((route) => route.isFirst);
}
