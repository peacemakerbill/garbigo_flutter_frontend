import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/brand_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_mark.dart';
import 'package:garbigo_frontend/core/widgets/theme_picker.dart';
import 'package:garbigo_frontend/features/auth/models/user_model.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';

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
    this.caption,
    this.group,
    this.maxWidth = 1100,
  });

  final String label;
  final IconData icon;
  final String? caption;

  /// A heading shown above this entry in the menu when it differs from the entry before it.
  final String? group;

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

class DashboardShell extends ConsumerStatefulWidget {
  const DashboardShell({
    super.key,
    required this.roleLabel,
    required this.destinations,
    this.showWallet = true,
  });

  final String roleLabel;
  final List<ShellDestination> destinations;
  final bool showWallet;

  @override
  ConsumerState<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends ConsumerState<DashboardShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _index = 0;
  late final ShellController _controller = ShellController(_select);

  void _select(int index) {
    if (index < 0 || index >= widget.destinations.length) return;
    setState(() => _index = index);
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  void _logout() {
    Helpers.showLogoutDialog(
      context,
      () => ref.read(authProvider.notifier).logout(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = ref.watch(userProvider).user;
    final wide = MediaQuery.of(context).size.width >= 900;
    final destination = widget.destinations[_index];

    final rail = _Rail(
      roleLabel: widget.roleLabel,
      destinations: widget.destinations,
      index: _index,
      onSelect: _select,
      user: user,
      onLogout: _logout,
    );

    final content = Column(
      children: [
        _TopBar(
          title: destination.label,
          caption: destination.caption,
          user: user,
          wide: wide,
          showWallet: widget.showWallet,
          onMenu: () => _scaffoldKey.currentState?.openDrawer(),
          onLogout: _logout,
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            child: KeyedSubtree(
              key: ValueKey<int>(_index),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: destination.maxWidth),
                  child: destination.builder(context, _controller),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      key: _scaffoldKey,
      drawer: wide
          ? null
          : Drawer(
              backgroundColor: p.surface,
              surfaceTintColor: Colors.transparent,
              shape: const RoundedRectangleBorder(),
              child: SafeArea(child: rail),
            ),
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  Container(
                    width: 256,
                    decoration: BoxDecoration(
                      color: p.surface,
                      border: Border(right: BorderSide(color: p.outline)),
                    ),
                    child: rail,
                  ),
                  Expanded(child: content),
                ],
              )
            : content,
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.caption,
    required this.user,
    required this.wide,
    required this.showWallet,
    required this.onMenu,
    required this.onLogout,
  });

  final String title;
  final String? caption;
  final UserModel? user;
  final bool wide;
  final bool showWallet;
  final VoidCallback onMenu;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.outline)),
      ),
      child: Row(
        children: [
          if (!wide)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: IconButton(
                tooltip: 'Menu',
                onPressed: onMenu,
                icon: Icon(Icons.menu, color: p.textStrong),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _display(p, 22),
                ),
                if (caption != null)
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
          if (showWallet)
            IconButton(
              tooltip: 'Wallet',
              onPressed: () => context.push('/wallet'),
              icon: Icon(Icons.account_balance_wallet_outlined, color: p.textStrong),
            ),
          const SizedBox(width: 4),
          const ThemePickerButton(),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.go('/profile'),
            icon: _Avatar(user: user, radius: 15),
          ),
          if (wide)
            IconButton(
              tooltip: 'Sign out',
              onPressed: onLogout,
              icon: Icon(Icons.logout, color: p.textStrong),
            ),
          const SizedBox(width: 6),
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

class _Rail extends StatelessWidget {
  const _Rail({
    required this.roleLabel,
    required this.destinations,
    required this.index,
    required this.onSelect,
    required this.user,
    required this.onLogout,
  });

  final String roleLabel;
  final List<ShellDestination> destinations;
  final int index;
  final ValueChanged<int> onSelect;
  final UserModel? user;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = [user?.firstName ?? '', user?.lastName ?? '']
        .where((part) => part.isNotEmpty)
        .join(' ');
    final corner = (p.radius * 0.6).clamp(2.0, 12.0).toDouble();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
          child: Row(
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
          ),
        ),
        Divider(color: p.outline),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            itemCount: destinations.length,
            itemBuilder: (context, i) {
              final selected = i == index;
              final destination = destinations[i];
              final heading = destination.group != null &&
                  (i == 0 || destinations[i - 1].group != destination.group);
              final entry = Padding(
                padding: const EdgeInsets.symmetric(vertical: 1.5),
                child: Material(
                  color: selected ? p.primarySoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(corner),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(
                            color: selected ? p.primary : Colors.transparent,
                            width: 3,
                          ),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Icon(
                            destination.icon,
                            size: 20,
                            color: selected ? p.primary : p.textMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              destination.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: selected ? p.textStrong : p.textMuted,
                                fontWeight:
                                    selected ? FontWeight.w700 : FontWeight.w500,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
              if (!heading) return entry;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(12, i == 0 ? 2 : 16, 12, 6),
                    child: Text(
                      destination.group!.toUpperCase(),
                      style: TextStyle(
                        color: p.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ),
                  entry,
                ],
              );
            },
          ),
        ),
        Divider(color: p.outline),
        Padding(
          padding: const EdgeInsets.all(12),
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
                      style: TextStyle(
                        color: p.textStrong,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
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
              IconButton(
                tooltip: 'Sign out',
                onPressed: onLogout,
                icon: Icon(Icons.logout, color: p.textMuted, size: 20),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
