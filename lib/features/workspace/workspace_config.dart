import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/theme/garbigo_theme.dart';
import 'package:garbigo_frontend/features/dashboards/admin_widgets/user_management_content.dart';
import 'package:garbigo_frontend/features/maps/collector_route_launcher.dart';
import 'package:garbigo_frontend/features/maps/map_lookup_page.dart';
import 'package:garbigo_frontend/features/messenger/chat_list_page.dart';
import 'package:garbigo_frontend/features/workspace/pages/client_collector_pages.dart';
import 'package:garbigo_frontend/features/workspace/pages/finance_pages.dart';
import 'package:garbigo_frontend/features/workspace/pages/forms.dart';
import 'package:garbigo_frontend/features/workspace/pages/request_specs.dart';
import 'package:garbigo_frontend/features/workspace/pages/staff_pages.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';

/// The sections each role sees. Every page talks to a real service endpoint.
class WorkspaceConfig {
  const WorkspaceConfig._();

  static List<ShellDestination> client() {
    // Section positions, used by the overview shortcuts below.
    const requestPickup = 1;
    const myPickups = 2;
    const collectors = 5;
    return [
      ShellDestination(
        label: 'Home',
        icon: Icons.home_outlined,
        caption: 'Your pickups, payments and collectors',
        builder: (context, shell) => ClientOverviewPage(
          shell: shell,
          destinations: (request: requestPickup, mine: myPickups, collectors: collectors),
        ),
      ),
      ShellDestination(
        label: 'Request pickup',
        icon: Icons.add_circle_outline,
        builder: (context, shell) => NewRequestPage(
          kind: pickupKind,
          onCreated: () => shell.goTo(myPickups),
        ),
      ),
      ShellDestination(
        label: 'My pickups',
        icon: Icons.delete_outline,
        builder: (context, shell) => const MyRequestsPage(kind: pickupKind),
      ),
      ShellDestination(
        label: 'Request septic service',
        icon: Icons.water_drop_outlined,
        builder: (context, shell) => NewRequestPage(
          kind: sewageKind,
          onCreated: () => shell.goTo(4),
        ),
      ),
      ShellDestination(
        label: 'My septic services',
        icon: Icons.plumbing_outlined,
        builder: (context, shell) => const MyRequestsPage(kind: sewageKind),
      ),
      ShellDestination(
        label: 'Collectors',
        icon: Icons.people_alt_outlined,
        builder: (context, shell) => const CollectorsPage(),
      ),
      ShellDestination(
        label: 'Repeating pickups',
        icon: Icons.event_repeat_outlined,
        builder: (context, shell) => const SchedulesPage(),
      ),
      ShellDestination(
        label: 'Saved places',
        icon: Icons.place_outlined,
        builder: (context, shell) => const SavedPlacesPage(),
      ),
      ShellDestination(
        label: 'Complaints',
        icon: Icons.flag_outlined,
        builder: (context, shell) => const MyComplaintsPage(),
      ),
      ShellDestination(
        label: 'Messages',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        builder: (context, shell) => const ChatListPage(),
      ),
      ShellDestination(
        label: 'Map lookup',
        icon: Icons.map_outlined,
        caption: 'Find an address and get directions',
        builder: (context, shell) => const MapLookupPage(),
      ),
    ];
  }

  static List<ShellDestination> collector() {
    return [
      ShellDestination(
        label: 'Today',
        icon: Icons.wb_sunny_outlined,
        caption: 'Jobs assigned to you',
        builder: (context, shell) => CollectorOverviewPage(shell: shell, jobsIndex: 1),
      ),
      ShellDestination(
        label: 'Pickup jobs',
        icon: Icons.assignment_outlined,
        builder: (context, shell) => const AssignedJobsPage(kind: pickupKind),
      ),
      ShellDestination(
        label: 'Septic jobs',
        icon: Icons.plumbing_outlined,
        builder: (context, shell) => const AssignedJobsPage(kind: sewageKind),
      ),
      ShellDestination(
        label: 'Route today',
        icon: Icons.alt_route,
        caption: 'Your jobs in the best order, with navigation',
        builder: (context, shell) => const CollectorRouteLauncher(),
      ),
      ShellDestination(
        label: 'Open pickups nearby',
        icon: Icons.near_me_outlined,
        builder: (context, shell) => const NearbyJobsPage(kind: pickupKind),
      ),
      ShellDestination(
        label: 'Open septic nearby',
        icon: Icons.water_drop_outlined,
        builder: (context, shell) => const NearbyJobsPage(kind: sewageKind),
      ),
      ShellDestination(
        label: 'Complaints',
        icon: Icons.flag_outlined,
        builder: (context, shell) => const MyComplaintsPage(),
      ),
      ShellDestination(
        label: 'Messages',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        builder: (context, shell) => const ChatListPage(),
      ),
      ShellDestination(
        label: 'Map lookup',
        icon: Icons.map_outlined,
        caption: 'Find an address and get directions',
        builder: (context, shell) => const MapLookupPage(),
      ),
    ];
  }

  static List<ShellDestination> admin() {
    return [
      ShellDestination(
        label: 'Overview',
        icon: Icons.dashboard_outlined,
        caption: 'The whole platform',
        builder: (context, shell) => const StatsOverviewPage(
          title: 'Platform overview',
          subtitle: 'Requests, people, complaints and revenue.',
        ),
      ),
      ShellDestination(
        label: 'Pickups',
        icon: Icons.delete_outline,
        builder: (context, shell) => const StaffRequestsPage(kind: pickupKind),
      ),
      ShellDestination(
        label: 'Septic services',
        icon: Icons.water_drop_outlined,
        builder: (context, shell) => const StaffRequestsPage(kind: sewageKind),
      ),
      ShellDestination(
        label: 'Complaints',
        icon: Icons.flag_outlined,
        builder: (context, shell) => const StaffComplaintsPage(),
      ),
      ShellDestination(
        label: 'Users',
        icon: Icons.groups_outlined,
        builder: (context, shell) => const StaffUsersPage(canManage: true),
      ),
      ShellDestination(
        label: 'Edit accounts',
        icon: Icons.manage_accounts_outlined,
        caption: 'Create, edit, archive and delete accounts',
        builder: (context, shell) => const _LegacyAccounts(),
      ),
      ShellDestination(
        label: 'Repeating pickups',
        icon: Icons.event_repeat_outlined,
        builder: (context, shell) => const StaffSchedulesPage(),
      ),
      ShellDestination(
        label: 'Ratings',
        icon: Icons.star_outline,
        builder: (context, shell) => const StaffRatingsPage(),
      ),
      ShellDestination(
        label: 'Money',
        icon: Icons.account_balance_outlined,
        builder: (context, shell) => const FinanceSummaryPage(),
      ),
      ShellDestination(
        label: 'Wallets',
        icon: Icons.wallet_outlined,
        builder: (context, shell) => const FinanceWalletsPage(canAdjust: true),
      ),
      ShellDestination(
        label: 'Needs a decision',
        icon: Icons.rule_folder_outlined,
        builder: (context, shell) => const ReconciliationPage(),
      ),
      ShellDestination(
        label: 'Gateway balances',
        icon: Icons.hub_outlined,
        builder: (context, shell) => const GatewayBalancesPage(),
      ),
      ShellDestination(
        label: 'Messages',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        builder: (context, shell) => const ChatListPage(),
      ),
      ShellDestination(
        label: 'Map lookup',
        icon: Icons.map_outlined,
        caption: 'Find an address and get directions',
        builder: (context, shell) => const MapLookupPage(),
      ),
    ];
  }

  static List<ShellDestination> operations() {
    return [
      ShellDestination(
        label: 'Overview',
        icon: Icons.dashboard_outlined,
        caption: 'Requests and collectors',
        builder: (context, shell) => const StatsOverviewPage(
          title: 'Operations overview',
          subtitle: 'How requests are moving and who is carrying them.',
          sections: {
            StatsSection.requests,
            StatsSection.perDay,
            StatsSection.collectors,
          },
        ),
      ),
      ShellDestination(
        label: 'Pickups',
        icon: Icons.delete_outline,
        builder: (context, shell) => const StaffRequestsPage(kind: pickupKind),
      ),
      ShellDestination(
        label: 'Septic services',
        icon: Icons.water_drop_outlined,
        builder: (context, shell) => const StaffRequestsPage(kind: sewageKind),
      ),
      ShellDestination(
        label: 'Repeating pickups',
        icon: Icons.event_repeat_outlined,
        builder: (context, shell) => const StaffSchedulesPage(),
      ),
      ShellDestination(
        label: 'Complaints',
        icon: Icons.flag_outlined,
        builder: (context, shell) => const StaffComplaintsPage(),
      ),
      ShellDestination(
        label: 'Needs a decision',
        icon: Icons.rule_folder_outlined,
        builder: (context, shell) => const ReconciliationPage(),
      ),
      ShellDestination(
        label: 'Wallets',
        icon: Icons.wallet_outlined,
        builder: (context, shell) => const FinanceWalletsPage(canAdjust: true),
      ),
      ShellDestination(
        label: 'Messages',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        builder: (context, shell) => const ChatListPage(),
      ),
      ShellDestination(
        label: 'Map lookup',
        icon: Icons.map_outlined,
        caption: 'Find an address and get directions',
        builder: (context, shell) => const MapLookupPage(),
      ),
    ];
  }

  static List<ShellDestination> finance() {
    return [
      ShellDestination(
        label: 'Money',
        icon: Icons.account_balance_outlined,
        caption: 'Balances, volumes and commission',
        builder: (context, shell) => const FinanceSummaryPage(),
      ),
      ShellDestination(
        label: 'Deposits',
        icon: Icons.south_west,
        builder: (context, shell) => const FinanceDepositsPage(),
      ),
      ShellDestination(
        label: 'Payouts',
        icon: Icons.north_east,
        builder: (context, shell) => const FinanceDisbursementsPage(),
      ),
      ShellDestination(
        label: 'Transfers',
        icon: Icons.swap_horiz,
        builder: (context, shell) => const FinanceTransfersPage(),
      ),
      ShellDestination(
        label: 'Payments',
        icon: Icons.receipt_long_outlined,
        builder: (context, shell) => const FinancePaymentsPage(),
      ),
      ShellDestination(
        label: 'Ledger',
        icon: Icons.menu_book_outlined,
        builder: (context, shell) => const FinanceLedgerPage(),
      ),
      ShellDestination(
        label: 'Wallets',
        icon: Icons.wallet_outlined,
        builder: (context, shell) => const FinanceWalletsPage(),
      ),
      ShellDestination(
        label: 'Gateway balances',
        icon: Icons.hub_outlined,
        builder: (context, shell) => const GatewayBalancesPage(),
      ),
      ShellDestination(
        label: 'Needs a decision',
        icon: Icons.rule_folder_outlined,
        builder: (context, shell) => const ReconciliationPage(),
      ),
      ShellDestination(
        label: 'Request revenue',
        icon: Icons.trending_up,
        builder: (context, shell) => const StatsOverviewPage(
          title: 'Request revenue',
          subtitle: 'What pickups and septic services brought in.',
          sections: {StatsSection.revenue},
        ),
      ),
    ];
  }

  static List<ShellDestination> support() {
    return [
      ShellDestination(
        label: 'Overview',
        icon: Icons.support_agent_outlined,
        caption: 'Complaints at a glance',
        builder: (context, shell) => const StatsOverviewPage(
          title: 'Support overview',
          subtitle: 'What customers are reporting and what is going stale.',
          sections: {StatsSection.complaints},
        ),
      ),
      ShellDestination(
        label: 'Complaints',
        icon: Icons.flag_outlined,
        builder: (context, shell) => const StaffComplaintsPage(),
      ),
      ShellDestination(
        label: 'Customers',
        icon: Icons.groups_outlined,
        builder: (context, shell) => const StaffUsersPage(),
      ),
      ShellDestination(
        label: 'Pickups',
        icon: Icons.delete_outline,
        builder: (context, shell) =>
            const StaffRequestsPage(kind: pickupKind, canEdit: false),
      ),
      ShellDestination(
        label: 'Septic services',
        icon: Icons.water_drop_outlined,
        builder: (context, shell) =>
            const StaffRequestsPage(kind: sewageKind, canEdit: false),
      ),
      ShellDestination(
        label: 'Messages',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        builder: (context, shell) => const ChatListPage(),
      ),
    ];
  }
}

/// The original account editor, kept on a light panel until it is restyled.
class _LegacyAccounts extends StatelessWidget {
  const _LegacyAccounts();

  @override
  Widget build(BuildContext context) {
    final light = GarbigoTheme.build(context.palette.legacyLight());
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.palette.radius * 1.4),
        child: Theme(
          data: light,
          child: const Material(
            color: Color(0xFFF8FAFC),
            child: UserManagementContent(),
          ),
        ),
      ),
    );
  }
}
