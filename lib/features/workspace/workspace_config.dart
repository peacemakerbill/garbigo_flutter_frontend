import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/features/admin/analytics_page.dart';
import 'package:garbigo_frontend/features/admin/applications_page.dart';
import 'package:garbigo_frontend/features/admin/name_checks_page.dart';
import 'package:garbigo_frontend/features/admin/command_centre_page.dart';
import 'package:garbigo_frontend/features/admin/live_ops_page.dart';
import 'package:garbigo_frontend/features/admin/money_disputes_page.dart';
import 'package:garbigo_frontend/features/admin/security_centre_page.dart';
import 'package:garbigo_frontend/features/admin/services_page.dart';
import 'package:garbigo_frontend/features/admin/system_page.dart';
import 'package:garbigo_frontend/features/admin/users_page.dart';
import 'package:garbigo_frontend/features/ai/screens/ai_page.dart';
import 'package:garbigo_frontend/features/applications/my_application_page.dart';
import 'package:garbigo_frontend/features/maps/collector_route_launcher.dart';
import 'package:garbigo_frontend/features/maps/map_lookup_page.dart';
import 'package:garbigo_frontend/features/messenger/chat_list_page.dart';
import 'package:garbigo_frontend/features/profile/widgets/profile_body.dart';
import 'package:garbigo_frontend/features/settings/document_settings_page.dart';
import 'package:garbigo_frontend/features/wallet/screens/wallet_screen.dart';
import 'package:garbigo_frontend/features/wallet/widgets/rates_panel.dart';
import 'package:garbigo_frontend/features/social/screens/explore_page.dart';
import 'package:garbigo_frontend/features/workspace/pages/account_pages.dart';
import 'package:garbigo_frontend/features/workspace/pages/client_collector_pages.dart';
import 'package:garbigo_frontend/features/workspace/pages/finance_pages.dart';
import 'package:garbigo_frontend/features/workspace/pages/gateway_balances_page.dart';
import 'package:garbigo_frontend/features/workspace/pages/request_hub_page.dart';
import 'package:garbigo_frontend/features/workspace/pages/request_specs.dart';
import 'package:garbigo_frontend/features/workspace/pages/staff_pages.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';

/// The pages and main menus each role sees. Every page talks to a real service endpoint. A menu with several pages shows
/// them as tabs, and the page positions stay fixed so pages can open each other by number.
class WorkspaceConfig {
  const WorkspaceConfig._();

  static Workspace client() {
    // Section positions, used by the overview shortcuts below.
    const requestPickup = 1;
    const myPickups = 1;
    const septic = 2;
    const collectors = 3;
    const schedules = 4;
    const places = 5;
    const complaints = 6;
    const messenger = 7;
    const becomeCollector = 9;
    const wallet = 10;
    final pages = <ShellDestination>[
      ShellDestination(
        label: 'Home',
        icon: Icons.home_outlined,
        caption: 'Your pickups, payments and collectors',
        builder: (context, shell) => ClientOverviewPage(
          shell: shell,
          destinations: (
            request: requestPickup,
            mine: myPickups,
            collectors: collectors,
            apply: becomeCollector,
            septic: septic,
            schedules: schedules,
            places: places,
            complaints: complaints,
            messenger: messenger,
          ),
        ),
      ),
      // Asking and following up live together, so each service is one tab.
      ShellDestination(
        label: 'Garbage pickup',
        icon: Icons.delete_outline,
        maxWidth: 1400,
        builder: (context, shell) => const RequestHubPage(kind: pickupKind),
      ),
      ShellDestination(
        label: 'Septic service',
        icon: Icons.water_drop_outlined,
        maxWidth: 1400,
        builder: (context, shell) => const RequestHubPage(kind: sewageKind),
      ),
      ShellDestination(
        label: 'Collectors',
        tab: 'Find collectors',
        icon: Icons.people_alt_outlined,
        builder: (context, shell) => const CollectorsPage(),
      ),
      ShellDestination(
        label: 'Repeating pickups',
        tab: 'Repeating',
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
        label: 'Messenger',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        maxWidth: 1500,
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
      ShellDestination(
        label: 'Wallet',
        icon: Icons.account_balance_wallet_outlined,
        caption: 'Add money, pay and send funds',
        maxWidth: 800,
        builder: (context, shell) => const WalletScreen(embedded: true, asPage: true),
      ),
    ];
    final explore = pages.length;
    final account = explore + 1;
    return _withAi(Workspace(
      pages: [...pages, _explorePage(), ..._account()],
      menus: [
        const ShellMenu(label: 'Home', icon: Icons.home_outlined, pages: [0]),
        const ShellMenu(label: 'Services', icon: Icons.delete_outline, pages: [requestPickup, septic, schedules, places]),
        const ShellMenu(label: 'Collectors', icon: Icons.people_alt_outlined, pages: [collectors, complaints, becomeCollector]),
        const ShellMenu(label: 'Wallet', icon: Icons.account_balance_wallet_outlined, pages: [wallet]),
        const ShellMenu(label: 'Messenger', icon: Icons.chat_bubble_outline, pages: [messenger]),
        const ShellMenu(label: 'Maps', icon: Icons.map_outlined, pages: [8]),
        ShellMenu(label: 'Social', icon: Icons.diversity_3_outlined, pages: [explore]),
        ShellMenu(label: 'Account', icon: Icons.person_outline, pages: [account, account + 1], isAccount: true),
      ],
    ));
  }

  static Workspace collector() {
    final pages = <ShellDestination>[
      ShellDestination(
        label: 'Today',
        icon: Icons.wb_sunny_outlined,
        caption: 'Jobs assigned to you',
        builder: (context, shell) => CollectorOverviewPage(shell: shell, jobsIndex: 1),
      ),
      ShellDestination(
        label: 'Pickup jobs',
        tab: 'Pickups',
        icon: Icons.assignment_outlined,
        builder: (context, shell) => const AssignedJobsPage(kind: pickupKind),
      ),
      ShellDestination(
        label: 'Septic jobs',
        tab: 'Septic',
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
        tab: 'Nearby pickups',
        icon: Icons.near_me_outlined,
        builder: (context, shell) => const NearbyJobsPage(kind: pickupKind),
      ),
      ShellDestination(
        label: 'Open septic nearby',
        tab: 'Nearby septic',
        icon: Icons.water_drop_outlined,
        builder: (context, shell) => const NearbyJobsPage(kind: sewageKind),
      ),
      ShellDestination(
        label: 'Complaints',
        icon: Icons.flag_outlined,
        builder: (context, shell) => const MyComplaintsPage(),
      ),
      ShellDestination(
        label: 'Messenger',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        maxWidth: 1500,
        builder: (context, shell) => const ChatListPage(),
      ),
      ShellDestination(
        label: 'Map lookup',
        icon: Icons.map_outlined,
        caption: 'Find an address and get directions',
        builder: (context, shell) => const MapLookupPage(),
      ),
      // Appended last (position 9) so none of the positions above move.
      ShellDestination(
        label: 'Wallet',
        icon: Icons.account_balance_wallet_outlined,
        caption: 'Your earnings, withdrawals and payments',
        maxWidth: 800,
        builder: (context, shell) => const WalletScreen(embedded: true, asPage: true),
      ),
    ];
    final explore = pages.length;
    final account = explore + 1;
    return _withAi(Workspace(
      pages: [...pages, _explorePage(), ..._account()],
      menus: [
        const ShellMenu(label: 'Today', icon: Icons.wb_sunny_outlined, pages: [0]),
        const ShellMenu(label: 'Jobs', icon: Icons.assignment_outlined, pages: [1, 2, 4, 5, 6]),
        const ShellMenu(label: 'Route', icon: Icons.alt_route, pages: [3]),
        const ShellMenu(label: 'Wallet', icon: Icons.account_balance_wallet_outlined, pages: [9]),
        const ShellMenu(label: 'Messenger', icon: Icons.chat_bubble_outline, pages: [7]),
        const ShellMenu(label: 'Maps', icon: Icons.map_outlined, pages: [8]),
        ShellMenu(label: 'Social', icon: Icons.diversity_3_outlined, pages: [explore]),
        ShellMenu(label: 'Account', icon: Icons.person_outline, pages: [account, account + 1], isAccount: true),
      ],
    ));
  }

  static Workspace admin() {
    // The order here must match AdminLinks, which the admin pages use to open each other.
    final pages = <ShellDestination>[
      ShellDestination(
        label: 'Pulse',
        icon: Icons.bolt_outlined,
        caption: 'What needs a person, and how the platform is doing',
        maxWidth: 1300,
        builder: (context, shell) => CommandCentrePage(shell: shell),
      ),
      ShellDestination(
        label: 'Live operations',
        tab: 'Live',
        icon: Icons.radar,
        caption: 'Collectors and open jobs on a live map',
        maxWidth: 1700,
        builder: (context, shell) => const LiveOpsPage(),
      ),
      ShellDestination(
        label: 'Analytics',
        icon: Icons.insights_outlined,
        caption: 'Trends and breakdowns for any period',
        maxWidth: 1300,
        builder: (context, shell) => const AnalyticsPage(),
      ),
      ShellDestination(
        label: 'Pickups',
        icon: Icons.delete_outline,
        builder: (context, shell) => const StaffRequestsPage(kind: pickupKind),
      ),
      ShellDestination(
        label: 'Septic services',
        tab: 'Septic',
        icon: Icons.water_drop_outlined,
        builder: (context, shell) => const StaffRequestsPage(kind: sewageKind),
      ),
      ShellDestination(
        label: 'Repeating pickups',
        tab: 'Repeating',
        icon: Icons.event_repeat_outlined,
        builder: (context, shell) => const StaffSchedulesPage(),
      ),
      ShellDestination(
        label: 'Complaints',
        icon: Icons.flag_outlined,
        builder: (context, shell) => const StaffComplaintsPage(),
      ),
      ShellDestination(
        label: 'Ratings',
        icon: Icons.star_outline,
        builder: (context, shell) => const StaffRatingsPage(),
      ),
      ShellDestination(
        label: 'Users',
        icon: Icons.groups_outlined,
        caption: 'Everyone on the platform, with state aware actions',
        maxWidth: 1300,
        builder: (context, shell) => const UsersPage(),
      ),
      ShellDestination(
        label: 'Collector applications',
        tab: 'Applications',
        icon: Icons.assignment_ind_outlined,
        caption: 'Review people who want to collect',
        builder: (context, shell) => const ApplicationsPage(),
      ),
      ShellDestination(
        label: 'Security centre',
        tab: 'Security',
        icon: Icons.shield_outlined,
        caption: 'Sign-ins, risk and accounts',
        maxWidth: 1300,
        builder: (context, shell) => SecurityCentrePage(shell: shell),
      ),
      ShellDestination(
        label: 'Finance and disputes',
        tab: 'Disputes',
        icon: Icons.gavel_outlined,
        caption: 'Decisions waiting, disputes and failed payments',
        maxWidth: 1300,
        builder: (context, shell) => MoneyDisputesPage(shell: shell),
      ),
      ShellDestination(
        label: 'Finance overview',
        tab: 'Overview',
        icon: Icons.account_balance_outlined,
        builder: (context, shell) => const FinanceSummaryPage(),
      ),
      ShellDestination(
        label: 'User wallets',
        tab: 'Wallets',
        icon: Icons.wallet_outlined,
        caption: 'Wallets of clients and collectors. Staff accounts hold none.',
        builder: (context, shell) => const FinanceWalletsPage(canAdjust: true),
      ),
      ShellDestination(
        label: 'Needs a decision',
        tab: 'Decisions',
        icon: Icons.rule_folder_outlined,
        builder: (context, shell) => const ReconciliationPage(),
      ),
      ShellDestination(
        label: 'Gateway balances',
        tab: 'Gateways',
        icon: Icons.hub_outlined,
        builder: (context, shell) => const GatewayBalancesPage(),
      ),
      ShellDestination(
        label: 'System health',
        icon: Icons.monitor_heart_outlined,
        caption: 'Services, data and the audit log',
        builder: (context, shell) => const SystemPage(),
      ),
      ShellDestination(
        label: 'Messenger',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        maxWidth: 1500,
        builder: (context, shell) => const ChatListPage(),
      ),
      ShellDestination(
        label: 'Map lookup',
        icon: Icons.map_outlined,
        caption: 'Find an address and get directions',
        builder: (context, shell) => const MapLookupPage(),
      ),
      ShellDestination(
        label: 'Name checks',
        tab: 'Name checks',
        icon: Icons.verified_user_outlined,
        caption: 'Confirm who is behind an M-Pesa number, till or paybill',
        builder: (context, shell) => const NameChecksPage(),
      ),
      ShellDestination(
        label: 'Services and settings',
        tab: 'Services',
        icon: Icons.tune_outlined,
        caption: 'Change any service setting, including email, with no restart',
        maxWidth: 1100,
        builder: (context, shell) => const ServicesPage(),
      ),
      ShellDestination(
        label: 'Exchange rates',
        tab: 'Rates',
        icon: Icons.swap_horiz,
        caption: 'The rates that turn other currencies into US dollars',
        maxWidth: 1000,
        builder: (context, shell) => const RatesPanel(),
      ),
      ShellDestination(
        label: 'Garbigo ledger',
        tab: 'Ledger',
        icon: Icons.menu_book_outlined,
        caption: 'Every commission and revenue entry the platform recorded',
        builder: (context, shell) => const FinanceLedgerPage(),
      ),
    ];
    final explore = pages.length;
    final documents = explore + 1;
    final account = explore + 2;
    return _withAi(Workspace(
      pages: [...pages, _explorePage(), _documentsPage(), ..._account()],
      menus: [
        const ShellMenu(label: 'Pulse', icon: Icons.bolt_outlined, pages: [0, 1, 2]),
        const ShellMenu(label: 'Operations', icon: Icons.local_shipping_outlined, pages: [3, 4, 5, 6]),
        const ShellMenu(label: 'Users', icon: Icons.groups_outlined, pages: [8]),
        const ShellMenu(label: 'Applications', icon: Icons.assignment_ind_outlined, pages: [9]),
        ShellMenu(label: 'Social', icon: Icons.diversity_3_outlined, pages: [explore, 7]),
        const ShellMenu(label: 'Finance', icon: Icons.payments_outlined, pages: [11, 12, 13, 14, 15, 19, 21, 22]),
        const ShellMenu(label: 'Messenger', icon: Icons.chat_bubble_outline, pages: [17]),
        const ShellMenu(label: 'Maps', icon: Icons.map_outlined, pages: [18]),
        const ShellMenu(label: 'Security', icon: Icons.shield_outlined, pages: [10]),
        const ShellMenu(label: 'System', icon: Icons.monitor_heart_outlined, pages: [16, 20]),
        ShellMenu(label: 'Settings', icon: Icons.settings_outlined, pages: [account + 1, documents]),
        ShellMenu(label: 'Account', icon: Icons.person_outline, pages: [account], isAccount: true),
      ],
    ));
  }

  static Workspace operations() {
    final pages = <ShellDestination>[
      ShellDestination(
        label: 'Overview',
        icon: Icons.dashboard_outlined,
        caption: 'Requests and collectors',
        builder: (context, shell) => StatsOverviewPage(
          shell: shell,
          requestsIndex: 1,
          complaintsIndex: 4,
          collectorsIndex: 9,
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
        tab: 'Septic',
        icon: Icons.water_drop_outlined,
        builder: (context, shell) => const StaffRequestsPage(kind: sewageKind),
      ),
      ShellDestination(
        label: 'Repeating pickups',
        tab: 'Repeating',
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
        tab: 'Decisions',
        icon: Icons.rule_folder_outlined,
        builder: (context, shell) => const ReconciliationPage(),
      ),
      ShellDestination(
        label: 'Wallets',
        icon: Icons.wallet_outlined,
        builder: (context, shell) => const FinanceWalletsPage(canAdjust: true),
      ),
      ShellDestination(
        label: 'Messenger',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        maxWidth: 1500,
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
        tab: 'Applications',
        icon: Icons.assignment_ind_outlined,
        caption: 'Review people who want to collect',
        builder: (context, shell) => const ApplicationsPage(),
      ),
      ShellDestination(
        label: 'Garbigo ledger',
        tab: 'Ledger',
        icon: Icons.menu_book_outlined,
        caption: 'Every commission and revenue entry the platform recorded',
        builder: (context, shell) => const FinanceLedgerPage(),
      ),
    ];
    final explore = pages.length;
    final documents = explore + 1;
    final account = explore + 2;
    return _withAi(Workspace(
      pages: [...pages, _explorePage(), _documentsPage(), ..._account()],
      menus: [
        const ShellMenu(label: 'Overview', icon: Icons.dashboard_outlined, pages: [0]),
        const ShellMenu(label: 'Requests', icon: Icons.delete_outline, pages: [1, 2, 3, 4]),
        const ShellMenu(label: 'Messenger', icon: Icons.chat_bubble_outline, pages: [7]),
        const ShellMenu(label: 'Finance', icon: Icons.payments_outlined, pages: [5, 6, 10]),
        const ShellMenu(label: 'Collectors', icon: Icons.assignment_ind_outlined, pages: [9]),
        const ShellMenu(label: 'Maps', icon: Icons.map_outlined, pages: [8]),
        ShellMenu(label: 'Social', icon: Icons.diversity_3_outlined, pages: [explore]),
        ShellMenu(label: 'Settings', icon: Icons.settings_outlined, pages: [account + 1, documents]),
        ShellMenu(label: 'Account', icon: Icons.person_outline, pages: [account], isAccount: true),
      ],
    ));
  }

  static Workspace finance() {
    final pages = <ShellDestination>[
      ShellDestination(
        label: 'Finance overview',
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
        label: 'Garbigo ledger',
        tab: 'Ledger',
        icon: Icons.menu_book_outlined,
        caption: 'Every commission and revenue entry the platform recorded',
        builder: (context, shell) => const FinanceLedgerPage(),
      ),
      ShellDestination(
        label: 'Wallets',
        icon: Icons.wallet_outlined,
        builder: (context, shell) => const FinanceWalletsPage(),
      ),
      ShellDestination(
        label: 'Gateway balances',
        tab: 'Gateways',
        icon: Icons.hub_outlined,
        builder: (context, shell) => const GatewayBalancesPage(),
      ),
      ShellDestination(
        label: 'Needs a decision',
        tab: 'Decisions',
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
        tab: 'Applications',
        icon: Icons.assignment_ind_outlined,
        caption: 'Review people who want to collect',
        builder: (context, shell) => const ApplicationsPage(),
      ),
      ShellDestination(
        label: 'Messenger',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        maxWidth: 1500,
        builder: (context, shell) => const ChatListPage(),
      ),
      ShellDestination(
        label: 'Map lookup',
        icon: Icons.map_outlined,
        caption: 'Find an address and get directions',
        builder: (context, shell) => const MapLookupPage(),
      ),
      ShellDestination(
        label: 'Name checks',
        tab: 'Name checks',
        icon: Icons.verified_user_outlined,
        caption: 'Confirm who is behind an M-Pesa number, till or paybill',
        builder: (context, shell) => const NameChecksPage(),
      ),
      ShellDestination(
        label: 'Exchange rates',
        tab: 'Rates',
        icon: Icons.swap_horiz,
        caption: 'The rates that turn other currencies into US dollars',
        maxWidth: 1000,
        builder: (context, shell) => const RatesPanel(),
      ),
    ];
    final explore = pages.length;
    final documents = explore + 1;
    final account = explore + 2;
    return _withAi(Workspace(
      pages: [...pages, _explorePage(), _documentsPage(), ..._account()],
      menus: [
        const ShellMenu(label: 'Finance', icon: Icons.account_balance_outlined, pages: [0, 9, 13, 14]),
        const ShellMenu(label: 'Flows', icon: Icons.swap_horiz, pages: [1, 2, 3, 4, 5]),
        const ShellMenu(label: 'Wallets', icon: Icons.wallet_outlined, pages: [6, 7, 8]),
        const ShellMenu(label: 'Messenger', icon: Icons.chat_bubble_outline, pages: [11]),
        const ShellMenu(label: 'Collectors', icon: Icons.assignment_ind_outlined, pages: [10]),
        const ShellMenu(label: 'Maps', icon: Icons.map_outlined, pages: [12]),
        ShellMenu(label: 'Social', icon: Icons.diversity_3_outlined, pages: [explore]),
        ShellMenu(label: 'Settings', icon: Icons.settings_outlined, pages: [account + 1, documents]),
        ShellMenu(label: 'Account', icon: Icons.person_outline, pages: [account], isAccount: true),
      ],
    ));
  }

  static Workspace support() {
    final pages = <ShellDestination>[
      ShellDestination(
        label: 'Overview',
        icon: Icons.support_agent_outlined,
        caption: 'Complaints at a glance',
        builder: (context, shell) => StatsOverviewPage(
          shell: shell,
          requestsIndex: 3,
          complaintsIndex: 1,
          peopleIndex: 2,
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
        tab: 'Septic',
        icon: Icons.water_drop_outlined,
        builder: (context, shell) =>
            const StaffRequestsPage(kind: sewageKind, canEdit: false),
      ),
      ShellDestination(
        label: 'Messenger',
        icon: Icons.chat_bubble_outline,
        caption: 'Chat with collectors and clients',
        maxWidth: 1500,
        builder: (context, shell) => const ChatListPage(),
      ),
      ShellDestination(
        label: 'Collector applications',
        tab: 'Applications',
        icon: Icons.assignment_ind_outlined,
        caption: 'Review people who want to collect',
        builder: (context, shell) => const ApplicationsPage(),
      ),
      ShellDestination(
        label: 'Map lookup',
        icon: Icons.map_outlined,
        caption: 'Find an address and get directions',
        builder: (context, shell) => const MapLookupPage(),
      ),
    ];
    final explore = pages.length;
    final documents = explore + 1;
    final account = explore + 2;
    return _withAi(Workspace(
      pages: [...pages, _explorePage(), _documentsPage(), ..._account()],
      menus: [
        const ShellMenu(label: 'Support', icon: Icons.support_agent_outlined, pages: [0, 1]),
        const ShellMenu(label: 'Customers', icon: Icons.groups_outlined, pages: [2]),
        const ShellMenu(label: 'Requests', icon: Icons.delete_outline, pages: [3, 4]),
        const ShellMenu(label: 'Messenger', icon: Icons.chat_bubble_outline, pages: [5]),
        const ShellMenu(label: 'Collectors', icon: Icons.assignment_ind_outlined, pages: [6]),
        const ShellMenu(label: 'Maps', icon: Icons.map_outlined, pages: [7]),
        ShellMenu(label: 'Social', icon: Icons.diversity_3_outlined, pages: [explore]),
        ShellMenu(label: 'Settings', icon: Icons.settings_outlined, pages: [account + 1, documents]),
        ShellMenu(label: 'Account', icon: Icons.person_outline, pages: [account], isAccount: true),
      ],
    ));
  }

  /// Garbigo AI, for every role. The page goes after the others so no page changes position, and its menu sits right
  /// after the first one so it is always close at hand.
  static Workspace _withAi(Workspace base) {
    final aiIndex = base.pages.length;
    final menus = [...base.menus];
    menus.insert(
      menus.isEmpty ? 0 : 1,
      ShellMenu(label: 'Garbigo AI', icon: Icons.auto_awesome, pages: [aiIndex]),
    );
    return Workspace(pages: [...base.pages, _aiPage()], menus: menus);
  }

  static ShellDestination _aiPage() {
    return ShellDestination(
      label: 'Garbigo AI',
      icon: Icons.auto_awesome,
      caption: 'Ask for anything your account can do',
      maxWidth: 900,
      builder: (context, shell) => const AiPage(),
    );
  }

  /// Find, follow and rate other people on the platform.
  static ShellDestination _explorePage() {
    return ShellDestination(
      label: 'Explore',
      icon: Icons.travel_explore_outlined,
      caption: 'Search people, follow them, read and leave ratings',
      maxWidth: 1100,
      builder: (context, shell) => const ExplorePage(),
    );
  }

  /// What exports look like by default. Staff roles export most.
  static ShellDestination _documentsPage() {
    return ShellDestination(
      label: 'Documents',
      icon: Icons.description_outlined,
      caption: 'How exported files look: type, paper, name, footer',
      maxWidth: 900,
      builder: (context, shell) => const DocumentSettingsPage(),
    );
  }

  /// Profile and appearance, added at the end of every role.
  static List<ShellDestination> _account() {
    return [
      ShellDestination(
        label: 'Profile',
        icon: Icons.person_outline,
        caption: 'Your picture, details and visits',
        maxWidth: 1000,
        builder: (context, shell) => const ProfileBody(),
      ),
      ShellDestination(
        label: 'Appearance',
        icon: Icons.palette_outlined,
        caption: 'Theme, font and menu style',
        maxWidth: 1000,
        builder: (context, shell) => const AppearancePage(),
      ),
    ];
  }
}
