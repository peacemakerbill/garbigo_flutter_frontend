import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_mark.dart';
import 'package:garbigo_frontend/core/widgets/glass_card.dart';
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
  });

  final String label;
  final IconData icon;
  final String? caption;
  final Widget Function(BuildContext context, ShellController shell) builder;
}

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
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            child: KeyedSubtree(
              key: ValueKey<int>(_index),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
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
              backgroundColor: p.backdropMid,
              child: SafeArea(
                child: _Rail(
                  roleLabel: widget.roleLabel,
                  destinations: widget.destinations,
                  index: _index,
                  onSelect: _select,
                  user: user,
                  onLogout: _logout,
                ),
              ),
            ),
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  SizedBox(
                    width: 264,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 0, 14),
                      child: GlassCard(
                        padding: EdgeInsets.zero,
                        child: _Rail(
                          roleLabel: widget.roleLabel,
                          destinations: widget.destinations,
                          index: _index,
                          onSelect: _select,
                          user: user,
                          onLogout: _logout,
                        ),
                      ),
                    ),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Row(
        children: [
          if (!wide)
            IconButton(
              tooltip: 'Menu',
              onPressed: onMenu,
              icon: Icon(Icons.menu, color: p.textStrong),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textStrong,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (caption != null)
                  Text(
                    caption!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted, fontSize: 12.5),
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
          const ThemePickerButton(),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.go('/profile'),
            icon: _Avatar(user: user, radius: 15),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: onLogout,
            icon: Icon(Icons.logout, color: p.textStrong),
          ),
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
      backgroundColor: tint(p.primary, 0.2),
      foregroundImage: url.isNotEmpty ? NetworkImage(url) : null,
      onForegroundImageError: url.isNotEmpty ? (_, __) {} : null,
      child: Text(
        initial,
        style: TextStyle(
          color: p.primary,
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.9,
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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
          child: Row(
            children: [
              const GarbigoMark(size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Garbigo',
                      style: TextStyle(
                        color: p.textStrong,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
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
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            itemCount: destinations.length,
            itemBuilder: (context, i) {
              final selected = i == index;
              final destination = destinations[i];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Material(
                  color: selected ? tint(p.primary, 0.16) : Colors.transparent,
                  borderRadius: BorderRadius.circular(p.radius),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(p.radius),
                    onTap: () => onSelect(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            destination.icon,
                            size: 21,
                            color: selected ? p.primary : p.textMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              destination.label,
                              style: TextStyle(
                                color: selected ? p.textStrong : p.textMuted,
                                fontWeight:
                                    selected ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                          ),
                          if (selected)
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: p.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Divider(color: tint(p.outline, 0.7), height: 1),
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
                icon: Icon(Icons.logout, color: p.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
