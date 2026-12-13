import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/navigation/open_pages.dart';
import 'package:garbigo_frontend/core/widgets/brand_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/appearance.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_mark.dart';
import 'package:garbigo_frontend/core/widgets/theme_picker.dart';
import 'package:garbigo_frontend/features/auth/models/user_model.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/workspace/widgets/global_search.dart';
import 'package:garbigo_frontend/features/workspace/widgets/hub_tabs.dart';
import 'package:garbigo_frontend/features/workspace/widgets/shell_navigation.dart';

/// Lets a page ask the shell to open another section.
class ShellController {
  ShellController(this._goTo);
  final void Function(int index) _goTo;
  void goTo(int index) => _goTo(index);
}

class ShellDestination {
  const ShellDestination({
    required this.label,
    required this.icon,
    required this.builder,
    this.tab,
    this.caption,
    this.maxWidth = 1100,
  });

  final String label;

  /// A shorter name for the tab this page gets inside its menu. The label is used when this is empty.
  final String? tab;
  final IconData icon;
  final String? caption;

  /// Widest the page may grow. Maps and wide charts ask for more room than the default.
  final double maxWidth;
  final Widget Function(BuildContext context, ShellController shell) builder;
}

TextStyle _display(GarbigoPalette p, double size, {Color? color}) => TextStyle(
      fontFamily: p.displayFont,
      fontWeight: FontWeight.w700,
      fontSize: size,
      color: color ?? p.textStrong,
      letterSpacing: -0.3,
      height: 1.15,
    );

/// A main menu. It owns one or more pages, which show as tabs under the top bar. [pages] are positions in the flat
/// page list, so any page can still open any other with ShellController.goTo.
class ShellMenu {
  const ShellMenu({
    required this.label,
    required this.icon,
    required this.pages,
    this.isAccount = false,
  });

  final String label;
  final IconData icon;
  final List<int> pages;

  /// The menu the profile picture in the top bar opens.
  final bool isAccount;
}

/// The pages and menus of one role.
class Workspace {
  const Workspace({required this.pages, required this.menus});

  final List<ShellDestination> pages;
  final List<ShellMenu> menus;
}

/// How many menus the bottom bar shows before the rest move into More.
const int _bottomSlots = 4;

class DashboardShell extends ConsumerStatefulWidget {
  const DashboardShell({
    super.key,
    required this.roleLabel,
    required this.destinations,
    required this.menus,
    this.showWallet = true,
  });

  final String roleLabel;
  final List<ShellDestination> destinations;
  final List<ShellMenu> menus;
  final bool showWallet;

  @override
  ConsumerState<DashboardShell> createState() => _DashboardShellState();
}

/// Tells the page area to draw again when the section or the More page changes, because that area lives in its own
/// page stack and does not rebuild with the dashboard.
class _PageAreaRefresh extends ChangeNotifier {
  void ping() => notifyListeners();
}

class _DashboardShellState extends ConsumerState<DashboardShell> {
  int _index = 0;
  bool _more = false;
  final Map<int, int> _lastPage = <int, int>{};
  late final ShellController _controller = ShellController(_select);

  /// Pages opened from a card, a person or a map stack up here, inside the content area. The menus stay on screen.
  final GlobalKey<NavigatorState> _pageStack = GlobalKey<NavigatorState>(debugLabel: 'garbigo-shell-pages');
  final _PageAreaRefresh _refresh = _PageAreaRefresh();

  int _menuOf(int page) {
    for (var m = 0; m < widget.menus.length; m++) {
      if (widget.menus[m].pages.contains(page)) return m;
    }
    return -1;
  }

  void _select(int index) {
    if (index < 0 || index >= widget.destinations.length) return;
    setState(() {
      _index = index;
      _more = false;
      final menu = _menuOf(index);
      if (menu >= 0) _lastPage[menu] = index;
    });
    // Choosing a section closes the pages that were opened on top of the previous one.
    _pageStack.currentState?.popUntil((route) => route.isFirst);
    _refresh.ping();
  }

  void _setMore(bool value) {
    setState(() => _more = value);
    _pageStack.currentState?.popUntil((route) => route.isFirst);
    _refresh.ping();
  }

  /// Opens the section another page asked for by label, then clears the request.
  void _answerRequest(String? label) {
    if (label == null) return;
    // A request may list several labels separated by a bar, in order of preference, because the same screen has a
    // different name for each role. The first one this role has is opened.
    var index = -1;
    for (final candidate in label.split('|')) {
      index = widget.destinations.indexWhere((d) => d.label == candidate.trim());
      if (index >= 0) break;
    }
    if (index >= 0) _select(index);
    ref.read(shellRequestProvider.notifier).state = null;
  }

  @override
  void dispose() {
    ShellNavigator.detach(_pageStack);
    _refresh.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    ShellNavigator.attach(_pageStack);
    // A request made while this dashboard was not on screen, such as "open this chat" from a profile page.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _answerRequest(ref.read(shellRequestProvider));
    });
  }

  void _openMenu(int menu) {
    if (menu < 0 || menu >= widget.menus.length) return;
    _select(_lastPage[menu] ?? widget.menus[menu].pages.first);
  }

  void _openAccount() {
    final menu = widget.menus.indexWhere((m) => m.isAccount);
    if (menu >= 0) _openMenu(menu);
  }

  /// The person's own profile, the first page of the Account menu, whichever account tab was open last.
  void _openProfile() {
    final menu = widget.menus.indexWhere((m) => m.isAccount);
    if (menu >= 0) _select(widget.menus[menu].pages.first);
  }

  void _search() {
    showGlobalSearch(
      context,
      destinations: widget.destinations,
      menus: widget.menus,
      onGo: _select,
    );
  }

  void _logout() {
    Helpers.showLogoutDialog(
      context,
      () => ref.read(authProvider.notifier).logout(),
    );
  }

  bool _sideMenu(double width, NavStyle style) {
    switch (style) {
      case NavStyle.side:
        return true;
      case NavStyle.bottom:
        return false;
      case NavStyle.auto:
        return width >= 900;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    ref.listen<String?>(shellRequestProvider, (previous, next) {
      if (next == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _answerRequest(next);
      });
    });
    final user = ref.watch(userProvider).user;
    final style = ref.watch(appearanceProvider).navStyle;
    final width = MediaQuery.of(context).size.width;
    final side = _sideMenu(width, style);
    final extended = side && width >= 1100;
    final menus = widget.menus;
    final destination = widget.destinations[_index];
    final menuIndex = _menuOf(_index);
    final menu = menuIndex >= 0 ? menus[menuIndex] : null;
    final tabs = menu?.pages ?? <int>[_index];
    final title = _more ? 'More' : (menu != null && tabs.length > 1 ? menu.label : destination.label);

    final content = Column(
      children: [
        _TopBar(
          title: title,
          caption: _more ? null : destination.caption,
          user: user,
          compact: width < 640,
          showWallet: widget.showWallet,
          onAccount: _openAccount,
          onSearch: _search,
        ),
        if (!_more && tabs.length > 1)
          HubTabs(
            tabs: [
              for (final page in tabs)
                HubTab(
                  label: widget.destinations[page].tab ?? widget.destinations[page].label,
                  icon: widget.destinations[page].icon,
                ),
            ],
            selected: tabs.indexOf(_index),
            onSelect: (i) => _select(tabs[i]),
          ),
        Expanded(child: _pageArea()),
      ],
    );

    final bottomMenus = menus.length > _bottomSlots + 1 ? _bottomSlots : menus.length;
    final hasMore = menus.length > bottomMenus;
    final bottomSelected = _more
        ? bottomMenus
        : (menuIndex >= 0 && menuIndex < bottomMenus)
            ? menuIndex
            : (hasMore ? bottomMenus : 0);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): _search,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _search,
      },
      child: Focus(
        autofocus: true,
        child: _frame(context, p, side, extended, content, menus, user, bottomMenus, hasMore, bottomSelected),
      ),
    );
  }

  /// The area under the top bar. It is a page stack of its own, so a page opened from a card slides in here with the
  /// side menu or the bottom bar still on screen, and the back arrow (or the system back) returns to the section.
  Widget _pageArea() {
    return NavigatorPopHandler(
      onPopWithResult: (Object? result) => _pageStack.currentState?.maybePop(result),
      child: Navigator(
        key: _pageStack,
        onGenerateRoute: (settings) => PageRouteBuilder<void>(
          settings: settings,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (context, animation, secondary) => ListenableBuilder(
            listenable: _refresh,
            builder: (context, _) => _sectionContent(context),
          ),
        ),
      ),
    );
  }

  /// The section the person chose, or the More page.
  Widget _sectionContent(BuildContext context) {
    final destination = widget.destinations[_index];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      child: _more
          ? KeyedSubtree(
              key: const ValueKey<String>('more'),
              child: Consumer(
                builder: (context, ref, _) => _MorePage(
                  menus: widget.menus,
                  from: _bottomSlots,
                  onOpen: _openMenu,
                  user: ref.watch(userProvider).user,
                  roleLabel: widget.roleLabel,
                  onProfile: _openProfile,
                  onLogout: _logout,
                ),
              ),
            )
          : KeyedSubtree(
              key: ValueKey<int>(_index),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: destination.maxWidth),
                  child: destination.builder(context, _controller),
                ),
              ),
            ),
    );
  }

  Widget _frame(
    BuildContext context,
    GarbigoPalette p,
    bool side,
    bool extended,
    Widget content,
    List<ShellMenu> menus,
    UserModel? user,
    int bottomMenus,
    bool hasMore,
    int bottomSelected,
  ) {
    final menuIndex = _menuOf(_index);
    return Scaffold(
      body: SafeArea(
        bottom: side,
        child: side
            ? Row(
                children: [
                  _Rail(
                    roleLabel: widget.roleLabel,
                    menus: menus,
                    selected: menuIndex,
                    extended: extended,
                    onSelect: _openMenu,
                    user: user,
                    onProfile: _openProfile,
                    onLogout: _logout,
                  ),
                  Expanded(child: content),
                ],
              )
            : content,
      ),
      bottomNavigationBar: side
          ? null
          : SafeArea(
              top: false,
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(top: BorderSide(color: p.outline)),
                ),
                child: NavigationBar(
                  height: 64,
                  backgroundColor: p.surface,
                  surfaceTintColor: Colors.transparent,
                  indicatorColor: p.primarySoft,
                  selectedIndex: bottomSelected,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  onDestinationSelected: (i) {
                    if (i < bottomMenus) {
                      _openMenu(i);
                    } else {
                      _setMore(true);
                    }
                  },
                  destinations: [
                    for (var i = 0; i < bottomMenus; i++)
                      NavigationDestination(
                        icon: Icon(menus[i].icon, color: p.textMuted),
                        selectedIcon: Icon(menus[i].icon, color: p.primary),
                        label: menus[i].label,
                      ),
                    if (hasMore)
                      NavigationDestination(
                        icon: Icon(Icons.grid_view_outlined, color: p.textMuted),
                        selectedIcon: Icon(Icons.grid_view, color: p.primary),
                        label: 'More',
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.caption,
    required this.user,
    required this.compact,
    required this.showWallet,
    required this.onAccount,
    required this.onSearch,
  });

  final String title;
  final String? caption;
  final UserModel? user;
  final bool compact;
  final bool showWallet;
  final VoidCallback onAccount;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: EdgeInsets.fromLTRB(compact ? 14 : 20, 10, compact ? 10 : 16, 10),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.outline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _display(p, compact ? 20 : 22),
                ),
                if (caption != null && !compact)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      caption!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textMuted, fontSize: 12.5),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Search everything (Ctrl+K)',
            onPressed: onSearch,
            icon: Icon(Icons.search, color: p.textStrong),
          ),
          if (showWallet)
            IconButton(
              tooltip: 'Wallet',
              onPressed: () => openWallet(context),
              icon: Icon(Icons.account_balance_wallet_outlined, color: p.textStrong),
            ),
          if (!compact) ...[
            const SizedBox(width: 4),
            const ThemePickerButton(),
          ],
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Account',
            onPressed: onAccount,
            icon: _Avatar(user: user, radius: 15),
          ),
          const SizedBox(width: 4),
          const BrandBadge(),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.user, this.radius = 18});

  final UserModel? user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final url = user?.profilePictureUrl ?? '';
    final initial = (user?.firstName.isNotEmpty ?? false)
        ? user!.firstName[0].toUpperCase()
        : (user?.username.isNotEmpty ?? false)
            ? user!.username[0].toUpperCase()
            : '?';
    return CircleAvatar(
      radius: radius,
      backgroundColor: p.primary,
      foregroundImage: url.isNotEmpty ? NetworkImage(url) : null,
      onForegroundImageError: url.isNotEmpty ? (_, __) {} : null,
      child: Text(
        initial,
        style: TextStyle(
          color: p.onPrimary,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.95,
        ),
      ),
    );
  }
}

/// The side menu. Wide windows get icons with names, narrower ones get a slim column of icons with small names.
class _Rail extends StatelessWidget {
  const _Rail({
    required this.roleLabel,
    required this.menus,
    required this.selected,
    required this.extended,
    required this.onSelect,
    required this.user,
    required this.onProfile,
    required this.onLogout,
  });

  final String roleLabel;
  final List<ShellMenu> menus;
  final int selected;
  final bool extended;
  final ValueChanged<int> onSelect;
  final UserModel? user;
  final VoidCallback onProfile;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = [user?.firstName ?? '', user?.lastName ?? '']
        .where((part) => part.isNotEmpty)
        .join(' ');
    final corner = (p.radius * 0.6).clamp(2.0, 12.0).toDouble();
    final width = extended ? 244.0 : 80.0;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(right: BorderSide(color: p.outline)),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(extended ? 18 : 0, 20, extended ? 18 : 0, 14),
            child: extended
                ? Row(
                    children: [
                      const GarbigoMark(size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Garbigo', style: _display(p, 21)),
                            const SizedBox(height: 2),
                            Text(
                              roleLabel.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : const Center(child: GarbigoMark(size: 38)),
          ),
          Divider(height: 1, color: p.outline),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: extended ? 10 : 8, vertical: 10),
              itemCount: menus.length,
              itemBuilder: (context, i) {
                final on = i == selected;
                final menu = menus[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Tooltip(
                    message: extended ? '' : menu.label,
                    child: Material(
                      color: on ? p.primarySoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(corner),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onSelect(i),
                        child: extended
                            ? Container(
                                constraints: const BoxConstraints(minHeight: 46),
                                decoration: BoxDecoration(
                                  border: Border(
                                    left: BorderSide(color: on ? p.primary : Colors.transparent, width: 3),
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Row(
                                  children: [
                                    Icon(menu.icon, size: 21, color: on ? p.primary : p.textMuted),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        menu.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: on ? p.textStrong : p.textMuted,
                                          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Padding(
                                padding: const EdgeInsets.symmetric(vertical: 9),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(menu.icon, size: 22, color: on ? p.primary : p.textMuted),
                                    const SizedBox(height: 4),
                                    Text(
                                      menu.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: on ? p.textStrong : p.textMuted,
                                        fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Divider(height: 1, color: p.outline),
          if (extended)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  // The picture and name open the profile.
                  Expanded(
                    child: Tooltip(
                      message: 'Open your profile',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(corner),
                        onTap: onProfile,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Row(
                            children: [
                              _Avatar(user: user),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name.isEmpty ? (user?.username ?? 'Signed in') : name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13.5),
                                    ),
                                    Text(
                                      user?.email ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: p.textMuted, fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sign out',
                    onPressed: onLogout,
                    icon: Icon(Icons.logout, color: p.textMuted, size: 20),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: 'Open your profile',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onProfile,
                      child: Padding(padding: const EdgeInsets.all(4), child: _Avatar(user: user)),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sign out',
                    onPressed: onLogout,
                    icon: Icon(Icons.logout, color: p.textMuted, size: 21),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The page behind the bottom bar's More button: the menus that did not fit, the person's details and sign out.
class _MorePage extends ConsumerWidget {
  const _MorePage({
    required this.menus,
    required this.from,
    required this.onOpen,
    required this.user,
    required this.roleLabel,
    required this.onProfile,
    required this.onLogout,
  });

  final List<ShellMenu> menus;
  final int from;
  final ValueChanged<int> onOpen;
  final UserModel? user;
  final String roleLabel;
  final VoidCallback onProfile;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final name = [user?.firstName ?? '', user?.lastName ?? '']
        .where((part) => part.isNotEmpty)
        .join(' ');
    final corner = (p.radius * 0.7).clamp(3.0, 14.0).toDouble();
    Widget row(IconData icon, String label, VoidCallback onTap, {Color? tone}) {
      final color = tone ?? p.textStrong;
      return Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(corner),
          side: BorderSide(color: p.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: tone == null ? p.primarySoft : tint(color, 0.12),
                    borderRadius: BorderRadius.circular(corner * 0.7),
                  ),
                  child: Icon(icon, size: 19, color: tone ?? p.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
                Icon(Icons.chevron_right, color: p.textMuted),
              ],
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(corner),
            border: Border.all(color: p.outline),
          ),
          child: Row(
            children: [
              _Avatar(user: user, radius: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? (user?.username ?? 'Signed in') : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _display(p, 17),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      roleLabel,
                      style: TextStyle(color: p.textMuted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        row(Icons.account_circle_outlined, 'My profile', onProfile),
        const SizedBox(height: 10),
        for (var i = from; i < menus.length; i++) ...[
          row(menus[i].icon, menus[i].label, () => onOpen(i)),
          const SizedBox(height: 10),
        ],
        row(Icons.palette_outlined, 'Appearance', () => showThemePicker(context)),
        const SizedBox(height: 10),
        row(Icons.logout, 'Sign out', onLogout, tone: p.danger),
      ],
    );
  }
}
