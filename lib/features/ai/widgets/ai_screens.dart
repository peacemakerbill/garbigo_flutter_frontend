import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/features/workspace/widgets/shell_navigation.dart';

/// The screens the assistant can open. Each key the service sends maps to the page names the roles use for it, in order
/// of preference. The dashboard opens the first name its role has, so one key works for every role.
class AiScreens {
  const AiScreens._();

  static const Map<String, String> _pages = {
    'home': 'Home|Today|Overview|Pulse|Finance overview',
    'pickups': 'Garbage pickup|Pickups|Pickup jobs',
    'septic': 'Septic service|Septic services|Septic jobs',
    'collectors': 'Collectors|Collector applications',
    'schedules': 'Repeating pickups',
    'places': 'Saved places',
    'complaints': 'Complaints',
    'messenger': 'Messenger',
    'maps': 'Map lookup',
    'wallet': 'Wallet|Wallets|User wallets',
    'explore': 'Explore',
    'profile': 'Profile',
    'appearance': 'Appearance',
    'jobs': 'Pickup jobs|Today',
    'route': 'Route today',
    'requests': 'Pickups|Garbage pickup',
    'users': 'Users|Customers',
    'applications': 'Collector applications|Become a collector',
    'finance': 'Finance overview|Needs a decision|Garbigo ledger',
    'security': 'Security centre',
    'system': 'System health',
    'reports': 'Analytics|Request revenue|Finance overview',
    'documents': 'Documents',
  };

  static const Map<String, String> _titles = {
    'home': 'Home',
    'pickups': 'Pickups',
    'septic': 'Septic service',
    'collectors': 'Collectors',
    'schedules': 'Repeating pickups',
    'places': 'Saved places',
    'complaints': 'Complaints',
    'messenger': 'Messenger',
    'maps': 'Map lookup',
    'wallet': 'Wallet',
    'explore': 'Explore',
    'profile': 'Profile',
    'appearance': 'Appearance',
    'jobs': 'Jobs',
    'route': 'Route today',
    'requests': 'Requests',
    'users': 'Users',
    'applications': 'Applications',
    'finance': 'Finance',
    'security': 'Security',
    'system': 'System health',
    'reports': 'Reports',
    'documents': 'Documents',
  };

  static bool known(String key) => _pages.containsKey(key);

  static String titleOf(String key) => _titles[key] ?? key;

  /// Asks the dashboard to open the page that goes with [key].
  static void open(WidgetRef ref, String key) {
    final pages = _pages[key];
    if (pages == null) return;
    ref.read(shellRequestProvider.notifier).state = pages;
  }
}
