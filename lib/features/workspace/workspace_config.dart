import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/theme/garbigo_theme.dart';
import 'package:garbigo_frontend/features/dashboards/admin_widgets/user_management_content.dart';
import 'package:garbigo_frontend/features/admin/analytics_page.dart';
import 'package:garbigo_frontend/features/admin/applications_page.dart';
import 'package:garbigo_frontend/features/admin/command_centre_page.dart';
import 'package:garbigo_frontend/features/admin/live_ops_page.dart';
import 'package:garbigo_frontend/features/admin/money_disputes_page.dart';
import 'package:garbigo_frontend/features/admin/security_centre_page.dart';
import 'package:garbigo_frontend/features/admin/system_page.dart';
import 'package:garbigo_frontend/features/applications/my_application_page.dart';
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
    // Appended after the sections above so none of their positions move.
    const becomeCollector = 11;
    return [
      ShellDestination(
        label: 'Home',
        icon: Icons.home_outlined,
        caption: 'Your pickups, payments and collectors',
        builder: (context, shell) => ClientOverviewPage(
          shell: shell,
          destinations: (request: requestPickup, mine: myPickups, collectors: collectors, apply: becomeCollector),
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
      ShellDestination(
        label: 'Become a collector',
        icon: Icons.local_shipping_outlined,
        caption: 'Apply to collect waste with Garbigo',
        builder: (context, shell) => const MyApplicationPage(),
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
    // The order here must match AdminLinks, which the admin pages use to open each other.
    return [
      ShellDestination(
        label: 'Command centre',
        icon: Icons.dashboard_outlined,
        caption: 'What needs a person, and how the platform is doing',
        group: 'Command',
        maxWidth: 1300,
        builder: (context, shell) => CommandCentrePage(shell: shell),
      ),
      ShellDestination(
        label: 'Live operations',
        icon: Icons.radar,
        caption: 'Collectors and open jobs on a live map',
        group: 'Command',
        maxWidth: 1700,
        builder: (context, shell) => const LiveOpsPage(),
      ),
      ShellDestination(
        label: 'Analytics',
        icon: Icons.insights_outlined,
        caption: 'Trends and breakdowns for any period',
        group: 'Command',
        maxWidth: 1300,
        builder: (context, shell) => const AnalyticsPage(),
      ),
      ShellDestination(
        label: 'Pickups',
        icon: Icons.delete_outline,
        group: 'Operations',
        builder: (context, shell) => const StaffRequestsPage(kind: pickupKind),
      ),
      ShellDestination(
        label: 'Septic services',
        icon: Icons.water_drop_outlined,
        group: 'Operations',
        builder: (context, shell) => const StaffRequestsPage(kind: sewageKind),
      ),
      ShellDestination(
        label: 'Repeating pickups',
        icon: Icons.event_repeat_outlined,
        group: 'Operations',
        builder: (context, shell) => const StaffSchedulesPage(),
      ),
      ShellDestination(
        label: 'Complaints',
        icon: Icons.flag_outlined,
        group: 'Operations',
        builder: (context, shell) => const StaffComplaintsPage(),
      ),
      ShellDestination(
        label: 'Ratings',
        icon: Icons.star_outline,
        group: 'Operations',
        builder: (context, shell) => const StaffRatingsPage(),
      ),
      ShellDestination(
        label: 'Users',
        icon: Icons.groups_outlined,
        group: 'People and security',
        builder: (context, shell) => const StaffUsersPage(canManage: true),
      ),
      ShellDestination(
        label: 'Collector applications',
        icon: Icons.assignment_ind_outlined,
        caption: 'Review people who want to collect',
        group: 'People and security',
        builder: (context, shell) => const ApplicationsPage(),
      ),
      ShellDestination(
        label: 'Security centre',
        icon: Icons.shield_outlined,
        caption: 'Sign-ins, risk and accounts',
        group: 'People and security',
        maxWidth: 1300,
        builder: (context, shell) => SecurityCentrePage(shell: shell),
      ),
      ShellDestination(
        label: 'Edit accounts',
        icon: Icons.manage_accounts_outlined,
        caption: 'Create, edit, archive and delete accounts',
        group: 'People and security',
        builder: (context, shell) => const _LegacyAccounts(),
      ),
      ShellDestination(
        label: 'Money and disputes',
        icon: Icons.gavel_outlined,
        caption: 'Decisions waiting, disputes and failed payments',
        group: 'Money',
        maxWidth: 1300,
        builder: (context, shell) => MoneyDisputesPage(shell: shell),
      ),
      ShellDestination(
        label: 'Money overview',
        icon: Icons.account_balance_outlined,
        group: 'Money',
        builder: (context, shell) => const FinanceSummaryPage(),
      ),
      ShellDestination(
        label: 'Wallets',
        icon: Icons.wallet_outlined,
        group: 'Money',
        builder: (context, shell) => const FinanceWalletsPage(canAdjust: true),
      ),
      ShellDestination(
        label: 'Needs a decision',
        icon: Icons.rule_folder_outlined,
        group: 'Money',
        builder: (context, shell) => const ReconciliationPage(),
      ),
      ShellDestination(
        label: 'Gateway balances',
        icon: Icons.hub_outlined,
        group: 'Money',
        builder: (context, shell) => const GatewayBalancesPage(),
      ),
      ShellDestination(
        label: 'System health',
        icon: Icons.monitor_heart_outlined,
        caption: 'Services, data and the audit log',
        group: 'System',
        builder: (context, shell) => const SystemPage(),
      ),
      ShellDestination(
        label: 'Messages',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        group: 'System',
        builder: (context, shell) => const ChatListPage(),
      ),
      ShellDestination(
        label: 'Map lookup',
        icon: Icons.map_outlined,
        caption: 'Find an address and get directions',
        group: 'System',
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
      ShellDestination(
        label: 'Collector applications',
        icon: Icons.assignment_ind_outlined,
        caption: 'Review people who want to collect',
        builder: (context, shell) => const ApplicationsPage(),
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
      ShellDestination(
        label: 'Collector applications',
        icon: Icons.assignment_ind_outlined,
        caption: 'Review people who want to collect',
        builder: (context, shell) => const ApplicationsPage(),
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
      ShellDestination(
        label: 'Collector applications',
        icon: Icons.assignment_ind_outlined,
        caption: 'Review people who want to collect',
        builder: (context, shell) => const ApplicationsPage(),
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
