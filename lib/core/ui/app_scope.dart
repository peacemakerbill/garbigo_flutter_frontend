import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/appearance.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';

/// Wraps the whole app with three things every screen should have:
///
///  * text that can be selected and copied anywhere
///  * the text size the person chose in Settings
///  * the toasts
///
/// Selecting text needs an overlay for its handles and menu, and the place MaterialApp calls its builder has none, so this
/// carries a small overlay of its own.
class AppScope extends ConsumerStatefulWidget {
  const AppScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppScope> createState() => _AppScopeState();
}

class _AppScopeState extends ConsumerState<AppScope> {
  late final OverlayEntry _entry = OverlayEntry(
    builder: (context) => SelectionArea(child: widget.child),
  );

  late final OverlayEntry _toasts = OverlayEntry(builder: (context) => const ToastLayer());

  @override
  void didUpdateWidget(AppScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry.markNeedsBuild();
  }

  @override
  void dispose() {
    _entry.dispose();
    _toasts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = ref.watch(appearanceProvider).textScale;
    final media = MediaQuery.of(context);
    final device = media.textScaler.scale(100) / 100;
    return MediaQuery(
      data: media.copyWith(textScaler: TextScaler.linear(device * scale)),
      child: Overlay(initialEntries: <OverlayEntry>[_entry, _toasts]),
    );
  }
}
