import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/files/pick_files.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/applications/file_save.dart';
import 'package:garbigo_frontend/features/admin/admin_data.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// A picture or document the person chose, held in memory until it is sent.
class PickedDoc {
  const PickedDoc({required this.bytes, required this.name, required this.mime});

  final Uint8List bytes;
  final String name;
  final String mime;
}

String mimeOf(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  return 'image/jpeg';
}

/// True where a camera is worth offering: phones, tablets and mobile browsers.
bool get cameraAvailable =>
    kIsWeb || defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

Future<PickedDoc?> pickFromCamera() async {
  final shot = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 92, maxWidth: 3000);
  if (shot == null) return null;
  final bytes = await shot.readAsBytes();
  final name = shot.name.isEmpty ? 'photo.jpg' : shot.name;
  return PickedDoc(bytes: bytes, name: name, mime: mimeOf(name));
}

Future<PickedDoc?> pickFromFiles({required bool imagesOnly}) async {
  final result = await pickFilesAnywhere(
    type: FileType.custom,
    allowedExtensions: imagesOnly ? const ['jpg', 'jpeg', 'png'] : const ['pdf', 'jpg', 'jpeg', 'png'],
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final file = result.files.first;
  final bytes = file.bytes;
  if (bytes == null) return null;
  return PickedDoc(bytes: bytes, name: file.name, mime: mimeOf(file.name));
}

/// Downloads a protected file from the auth service with the signed in person's token.
Future<Uint8List> fetchBytes(WidgetRef ref, String path) async {
  final response = await ref.read(rootDioProvider).get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      );
  return Uint8List.fromList(response.data ?? const <int>[]);
}

/// Saves a protected file where the person chooses.
Future<bool> downloadTo(WidgetRef ref, String path, String fileName) async {
  final bytes = await fetchBytes(ref, path);
  return saveBytesAs(fileName, bytes);
}

Color applicationTone(BuildContext context, String status) {
  final p = context.palette;
  switch (status) {
    case 'SUBMITTED':
      return p.warning;
    case 'PROCESSING':
      return p.secondary;
    case 'MORE_INFO_NEEDED':
      return p.tertiary;
    case 'VERIFIED':
      return p.primary;
    case 'ACCEPTED':
      return p.success;
    case 'REJECTED':
      return p.danger;
    default:
      return p.textMuted;
  }
}

Color identityTone(BuildContext context, String state) {
  final p = context.palette;
  switch (state) {
    case 'CONFIRMED':
      return p.success;
    case 'CHECK_PASSED':
      return p.primary;
    case 'MANUAL':
      return p.secondary;
    case 'NEEDS_NUMBER':
      return p.tertiary;
    case 'CHECK_FAILED':
    case 'REJECTED':
      return p.danger;
    default:
      return p.textMuted;
  }
}

String identityShortLabel(String state) {
  switch (state) {
    case 'CONFIRMED':
      return 'ID confirmed';
    case 'CHECK_PASSED':
      return 'ID check passed';
    case 'MANUAL':
      return 'ID needs a hand check';
    case 'NEEDS_NUMBER':
      return 'ID number needed';
    case 'CHECK_FAILED':
      return 'ID check failed';
    case 'REJECTED':
      return 'ID rejected';
    default:
      return 'ID not checked';
  }
}

bool isImageDoc(Json doc) => text(doc['mimeType']).startsWith('image/');

/// A protected picture. It loads with the person's token, fits its box, and opens full screen with pinch to zoom.
class AuthImage extends ConsumerStatefulWidget {
  const AuthImage({super.key, required this.path, this.height = 180, this.title});

  final String path;
  final double height;
  final String? title;

  @override
  ConsumerState<AuthImage> createState() => _AuthImageState();
}

class _AuthImageState extends ConsumerState<AuthImage> {
  Uint8List? _bytes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AuthImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      _bytes = null;
      _error = null;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final bytes = await fetchBytes(ref, widget.path);
      if (!mounted) return;
      setState(() => _bytes = bytes);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = failureMessage(e));
    }
  }

  void _open() {
    final bytes = _bytes;
    if (bytes == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 6,
                child: Center(child: Image.memory(bytes, fit: BoxFit.contain)),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: IconButton.filled(
                tooltip: 'Close',
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close),
              ),
            ),
            if (widget.title != null)
              Positioned(
                top: 20,
                left: 20,
                child: Text(widget.title!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bytes = _bytes;
    return ClipRRect(
      borderRadius: BorderRadius.circular((p.radius * 0.6).clamp(2.0, 12.0).toDouble()),
      child: Container(
        height: widget.height,
        width: double.infinity,
        color: p.surfaceAlt,
        child: bytes != null
            ? InkWell(
                onTap: _open,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(bytes, fit: BoxFit.contain),
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.zoom_out_map, color: Colors.white, size: 16),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : Center(
                child: _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: p.textMuted, fontSize: 12)),
                      )
                    : SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: p.primary),
                      ),
              ),
      ),
    );
  }
}

/// A ring that fills to [percent] and counts up as it draws.
class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, required this.percent, this.size = 84, this.label});

  final int percent;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: percent.clamp(0, 100) / 100),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(value: value, track: p.outline, fill: p.primary),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(value * 100).round()}%',
                    style: TextStyle(
                      color: p.textStrong,
                      fontFamily: p.displayFont,
                      fontWeight: FontWeight.w800,
                      fontSize: size * 0.24,
                    ),
                  ),
                  if (label != null)
                    Text(label!, style: TextStyle(color: p.textMuted, fontSize: size * 0.12)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.value, required this.track, required this.fill});

  final double value;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.09;
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    paint.color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    paint.color = fill;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false, paint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value || old.track != track || old.fill != fill;
}

const List<String> journeyCodes = ['DRAFT', 'SUBMITTED', 'PROCESSING', 'VERIFIED', 'ACCEPTED'];
const List<String> journeyLabels = ['Draft', 'Sent', 'In review', 'Verified', 'Collector'];

/// The road from draft to collector. A collection truck drives to the step the application has reached, and the track
/// behind it fills in. A returned application parks the truck on the review step in the warning colour, and a closed one
/// stops where it ended in the danger colour.
class ApplicationJourney extends StatelessWidget {
  const ApplicationJourney({super.key, required this.status});

  final String status;

  int get _step {
    switch (status) {
      case 'DRAFT':
        return 0;
      case 'SUBMITTED':
        return 1;
      case 'PROCESSING':
      case 'MORE_INFO_NEEDED':
        return 2;
      case 'VERIFIED':
        return 3;
      case 'ACCEPTED':
        return 4;
      case 'REJECTED':
        return 2;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = applicationTone(context, status);
    final step = _step;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final slot = width / journeyCodes.length;
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: step.toDouble()),
          duration: const Duration(milliseconds: 1100),
          curve: Curves.easeInOutCubic,
          builder: (context, at, _) {
            final truckLeft = slot * 0.5 + slot * at - 13;
            return SizedBox(
              height: 74,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _TrackPainter(
                        count: journeyCodes.length,
                        at: at,
                        track: p.outline,
                        done: p.primary,
                        now: tone,
                        surface: p.surface,
                      ),
                    ),
                  ),
                  Positioned(
                    left: truckLeft,
                    top: 2,
                    child: Icon(Icons.local_shipping, size: 26, color: tone),
                  ),
                  for (var i = 0; i < journeyCodes.length; i++)
                    Positioned(
                      left: slot * i,
                      width: slot,
                      bottom: 0,
                      child: Text(
                        journeyLabels[i],
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: i <= step ? p.textStrong : p.textMuted,
                          fontWeight: i == step ? FontWeight.w800 : FontWeight.w500,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _TrackPainter extends CustomPainter {
  const _TrackPainter({
    required this.count,
    required this.at,
    required this.track,
    required this.done,
    required this.now,
    required this.surface,
  });

  final int count;
  final double at;
  final Color track;
  final Color done;
  final Color now;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / count;
    const y = 42.0;
    final paint = Paint()
      ..isAntiAlias = true
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final startX = slot * 0.5;
    final endX = slot * (count - 0.5);
    paint.color = track;
    canvas.drawLine(Offset(startX, y), Offset(endX, y), paint);
    paint.color = done;
    canvas.drawLine(Offset(startX, y), Offset(startX + slot * at, y), paint);
    for (var i = 0; i < count; i++) {
      final cx = slot * (i + 0.5);
      final reached = i <= at + 0.01;
      final current = (i - at).abs() < 0.5;
      paint
        ..style = PaintingStyle.fill
        ..color = surface;
      canvas.drawCircle(Offset(cx, y), 9, paint);
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = reached ? (current ? now : done) : track;
      canvas.drawCircle(Offset(cx, y), 9, paint);
      if (reached) {
        paint
          ..style = PaintingStyle.fill
          ..color = current ? now : done;
        canvas.drawCircle(Offset(cx, y), 4.5, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TrackPainter old) =>
      old.at != at || old.track != track || old.done != done || old.now != now || old.surface != surface;
}

/// A small heading with an icon, used to open each block of a screen.
class BlockTitle extends StatelessWidget {
  const BlockTitle(this.title, {super.key, this.icon, this.trailing});

  final String title;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        if (icon != null) ...[
          Icon(icon, color: p.primary, size: 20),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            title,
            style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 16.5, fontWeight: FontWeight.w700),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
