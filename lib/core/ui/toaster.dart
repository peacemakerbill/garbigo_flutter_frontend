import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// What a toast is telling the person.
enum ToastKind { success, error, warning, info }

class ToastAction {
  const ToastAction(this.label, this.onPressed);

  final String label;
  final VoidCallback onPressed;
}

class ToastItem {
  ToastItem({
    required this.id,
    required this.kind,
    required this.message,
    this.title,
    this.action,
    this.duration = const Duration(seconds: 4),
    this.automatic = false,
  });

  final int id;
  final ToastKind kind;
  final String message;
  final String? title;
  final ToastAction? action;
  final Duration duration;

  /// Raised by the network layer for an action nobody wrote a message for. A hand written toast that follows replaces it,
  /// so one action never shows two toasts.
  final bool automatic;
  final DateTime shownAt = DateTime.now();
}

/// Messages that appear in a corner and leave by themselves. Works from anywhere, with no context.
///
/// Toaster.success('User updated');
/// Toaster.error('Could not save');
class Toaster {
  Toaster._();

  static final ValueNotifier<List<ToastItem>> items = ValueNotifier<List<ToastItem>>(const <ToastItem>[]);
  static int _next = 1;
  static const int _most = 4;

  static void show(
    String message, {
    ToastKind kind = ToastKind.info,
    String? title,
    ToastAction? action,
    Duration? duration,
    bool automatic = false,
  }) {
    final text = message.trim();
    if (text.isEmpty) return;
    var list = List<ToastItem>.of(items.value);
    // The same words twice in a row are one toast.
    if (list.any((t) => t.message == text && t.kind == kind)) return;
    if (!automatic) {
      final now = DateTime.now();
      list.removeWhere((t) => t.automatic && now.difference(t.shownAt) < const Duration(seconds: 3));
    }
    final length = kind == ToastKind.error ? 7 : 4;
    list.add(ToastItem(
      id: _next++,
      kind: kind,
      message: text,
      title: title,
      action: action,
      automatic: automatic,
      duration: duration ?? Duration(seconds: text.length > 90 ? length + 3 : length),
    ));
    while (list.length > _most) {
      list.removeAt(0);
    }
    items.value = list;
  }

  static void success(String message, {String? title, ToastAction? action}) =>
      show(message, kind: ToastKind.success, title: title, action: action);

  static void error(String message, {String? title, ToastAction? action}) =>
      show(message, kind: ToastKind.error, title: title, action: action);

  static void warning(String message, {String? title, ToastAction? action}) =>
      show(message, kind: ToastKind.warning, title: title, action: action);

  static void info(String message, {String? title, ToastAction? action}) =>
      show(message, kind: ToastKind.info, title: title, action: action);

  static void dismiss(int id) {
    final list = items.value;
    if (!list.any((t) => t.id == id)) return;
    items.value = [for (final t in list) if (t.id != id) t];
  }

  static void clear() => items.value = const <ToastItem>[];
}

/// Draws the toasts over the app. Wide windows put them top right, phones put them along the top. It is meant to be one
/// entry of an overlay, so the tooltips and buttons inside the toasts have an overlay of their own to use.
class ToastLayer extends StatelessWidget {
  const ToastLayer({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return Stack(
      children: [
        Positioned(
          top: 0,
          right: 0,
          left: wide ? null : 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: ValueListenableBuilder<List<ToastItem>>(
                valueListenable: Toaster.items,
                builder: (context, list, _) {
                  if (list.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    width: wide ? 380 : double.infinity,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _ToastCard(key: ValueKey<int>(item.id), item: item),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ToastCard extends StatefulWidget {
  const _ToastCard({super.key, required this.item});

  final ToastItem item;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard> with SingleTickerProviderStateMixin {
  late final AnimationController _life = AnimationController(vsync: this, duration: widget.item.duration);
  bool _in = false;

  @override
  void initState() {
    super.initState();
    _life.addStatusListener((status) {
      if (status == AnimationStatus.completed) Toaster.dismiss(widget.item.id);
    });
    _life.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _in = true);
    });
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Color _accent(GarbigoPalette p) {
    switch (widget.item.kind) {
      case ToastKind.success:
        return p.success;
      case ToastKind.error:
        return p.danger;
      case ToastKind.warning:
        return p.warning;
      case ToastKind.info:
        return p.primary;
    }
  }

  IconData get _icon {
    switch (widget.item.kind) {
      case ToastKind.success:
        return Icons.check_circle_outline;
      case ToastKind.error:
        return Icons.error_outline;
      case ToastKind.warning:
        return Icons.warning_amber_rounded;
      case ToastKind.info:
        return Icons.info_outline;
    }
  }

  String get _heading {
    final given = widget.item.title;
    if (given != null && given.isNotEmpty) return given;
    switch (widget.item.kind) {
      case ToastKind.success:
        return 'Done';
      case ToastKind.error:
        return 'That did not work';
      case ToastKind.warning:
        return 'Please note';
      case ToastKind.info:
        return 'Notice';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final accent = _accent(p);
    final radius = BorderRadius.circular((p.radius * 0.9).clamp(4.0, 16.0).toDouble());
    return MouseRegion(
      onEnter: (_) => _life.stop(),
      onExit: (_) {
        if (mounted && _life.status != AnimationStatus.completed) _life.forward();
      },
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        offset: _in ? Offset.zero : const Offset(0.25, 0),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: _in ? 1 : 0,
          child: Material(
            color: p.surface,
            elevation: 6,
            shadowColor: const Color(0x33000000),
            shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: tint(accent, 0.5))),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(width: 5, color: accent),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 6, 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(color: tint(accent, 0.14), shape: BoxShape.circle),
                                child: Icon(_icon, size: 19, color: accent),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _heading,
                                      style: TextStyle(
                                        color: p.textStrong,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.item.message,
                                      style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.35),
                                    ),
                                    if (widget.item.action != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: TextButton(
                                          onPressed: () {
                                            widget.item.action!.onPressed();
                                            Toaster.dismiss(widget.item.id);
                                          },
                                          style: TextButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            minimumSize: const Size(0, 28),
                                            foregroundColor: accent,
                                          ),
                                          child: Text(widget.item.action!.label),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Dismiss',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => Toaster.dismiss(widget.item.id),
                                icon: Icon(Icons.close, size: 17, color: p.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedBuilder(
                  animation: _life,
                  builder: (context, _) => LinearProgressIndicator(
                    value: 1 - _life.value,
                    minHeight: 3,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(tint(accent, 0.6)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
