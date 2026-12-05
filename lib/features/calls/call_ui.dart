import 'dart:math' as math;

import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:material_ui/material_ui.dart';

// Small helpers the call screens share. The call screen is always dark, whatever theme the app uses.

/// A short message on the app's toast layer.
void callToast(BuildContext context, String message, {bool error = false}) {
  Toaster.show(message, kind: error ? ToastKind.error : ToastKind.info);
}

/// Says what went wrong in plain words.
void callError(BuildContext context, Object error) {
  Toaster.show(describeServiceError(error), kind: ToastKind.error);
}

/// A sheet that is a centred card on wide screens and phones alike.
Future<T?> showCallSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = true,
  Color? backgroundColor,
  ShapeBorder? shape,
  double maxWidth = 560,
}) {
  return showDialog<T>(
    context: context,
    useSafeArea: useSafeArea,
    builder: (ctx) {
      final size = MediaQuery.sizeOf(ctx);
      final width = math.min(maxWidth, size.width - 32);
      return Dialog(
        backgroundColor: backgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: shape ?? RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SizedBox(
          width: width,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: math.max(240, size.height * 0.86)),
            child: MediaQuery.removeViewInsets(context: ctx, removeBottom: true, child: Builder(builder: builder)),
          ),
        ),
      );
    },
  );
}

/// Asks before something that cannot be taken back. True when the person confirms.
Future<bool> callConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: const Color(0xFFE5484D)) : null,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

/// A round picture, or the person's initials when there is none.
class CallAvatar extends StatelessWidget {
  const CallAvatar({super.key, required this.initials, this.imageUrl, this.size = 44});

  final String initials;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final has = imageUrl != null && imageUrl!.isNotEmpty;
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: const Color(0xFF24352D),
      child: Text(initials, style: TextStyle(color: const Color(0xFFF1F5F3), fontWeight: FontWeight.w800, fontSize: size * 0.36)),
    );
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: has
            ? Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
                loadingBuilder: (context, child, progress) => progress == null ? child : fallback,
              )
            : fallback,
      ),
    );
  }
}
