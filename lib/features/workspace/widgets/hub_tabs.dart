import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// One tab in a [HubTabs] strip.
class HubTab {
  const HubTab({required this.label, this.icon, this.badge});

  final String label;
  final IconData? icon;

  /// A small count shown after the label, for example pending items.
  final int? badge;
}

/// The row of tabs under the top bar. A menu with several pages shows one tab per page. The row scrolls sideways when
/// the tabs do not fit, with the mouse, the finger or the arrows at either end, and it keeps the chosen tab in view.
class HubTabs extends StatefulWidget {
  const HubTabs({super.key, required this.tabs, required this.selected, required this.onSelect});

  final List<HubTab> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  State<HubTabs> createState() => _HubTabsState();
}

class _HubTabsState extends State<HubTabs> {
  final ScrollController _scroll = ScrollController();
  late List<GlobalKey> _keys = List<GlobalKey>.generate(widget.tabs.length, (_) => GlobalKey());
  bool _canLeft = false;
  bool _canRight = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_measure);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measure();
      _reveal();
    });
  }

  @override
  void didUpdateWidget(covariant HubTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabs.length != widget.tabs.length) {
      _keys = List<GlobalKey>.generate(widget.tabs.length, (_) => GlobalKey());
    }
    if (oldWidget.selected != widget.selected || oldWidget.tabs.length != widget.tabs.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _measure();
        _reveal();
      });
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_measure);
    _scroll.dispose();
    super.dispose();
  }

  void _measure() {
    if (!_scroll.hasClients) return;
    final left = _scroll.offset > 2;
    final right = _scroll.offset < _scroll.position.maxScrollExtent - 2;
    if (left != _canLeft || right != _canRight) {
      setState(() {
        _canLeft = left;
        _canRight = right;
      });
    }
  }

  void _reveal() {
    if (!mounted || widget.selected < 0 || widget.selected >= _keys.length) return;
    final context = _keys[widget.selected].currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: 0.5,
    );
  }

  void _nudge(double direction) {
    if (!_scroll.hasClients) return;
    final target = (_scroll.offset + direction * 240).clamp(0.0, _scroll.position.maxScrollExtent).toDouble();
    _scroll.animateTo(target, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.outline)),
      ),
      child: Row(
        children: [
          _Arrow(visible: _canLeft, icon: Icons.chevron_left, onTap: () => _nudge(-1)),
          Expanded(
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: <PointerDeviceKind>{
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                  PointerDeviceKind.stylus,
                },
                scrollbars: false,
              ),
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    for (var i = 0; i < widget.tabs.length; i++)
                      _TabButton(
                        key: _keys[i],
                        tab: widget.tabs[i],
                        selected: i == widget.selected,
                        onTap: () => widget.onSelect(i),
                      ),
                  ],
                ),
              ),
            ),
          ),
          _Arrow(visible: _canRight, icon: Icons.chevron_right, onTap: () => _nudge(1)),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({super.key, required this.tab, required this.selected, required this.onTap});

  final HubTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = selected ? p.primary : p.textMuted;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: selected ? p.primary : Colors.transparent, width: 3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (tab.icon != null) ...[
              Icon(tab.icon, size: 17, color: color),
              const SizedBox(width: 7),
            ],
            Text(
              tab.label,
              maxLines: 1,
              style: TextStyle(
                color: selected ? p.textStrong : p.textMuted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 14,
              ),
            ),
            if ((tab.badge ?? 0) > 0) ...[
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: p.danger, borderRadius: BorderRadius.circular(10)),
                child: Text(
                  tab.badge! > 99 ? '99+' : '${tab.badge}',
                  style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.visible, required this.icon, required this.onTap});

  final bool visible;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: 30,
      child: visible
          ? InkWell(
              onTap: onTap,
              child: Center(child: Icon(icon, size: 22, color: p.textMuted)),
            )
          : null,
    );
  }
}
