import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import 'export_models.dart';

// Pictures and fonts an export needs, read from the app and from the person's own pictures.

Future<Uint8List?> _asset(String path) async {
  try {
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    return null;
  }
}

ExportFonts? _cachedFonts;

/// The font files a PDF prints with. Read once.
Future<ExportFonts> loadExportFonts() async {
  final cached = _cachedFonts;
  if (cached != null) return cached;
  final fonts = ExportFonts(
    sans: await _asset('assets/fonts/Inter-400.ttf'),
    sansBold: await _asset('assets/fonts/Inter-700.ttf'),
    serif: await _asset('assets/fonts/SourceSerif4-400.ttf'),
    serifBold: await _asset('assets/fonts/SourceSerif4-700.ttf'),
    mono: await _asset('assets/fonts/JetBrainsMono-400.ttf'),
    monoBold: await _asset('assets/fonts/JetBrainsMono-700.ttf'),
  );
  _cachedFonts = fonts;
  return fonts;
}

/// A picture the person chose, turned into a PNG no bigger than [maxSide] pixels on its long side. Any picture type the app
/// can show is accepted, so a WebP or a phone photo works too. Null when the file is not a picture.
Future<Uint8List?> preparePicture(Uint8List bytes, {int maxSide = 700}) async {
  try {
    final probe = await ui.instantiateImageCodec(bytes);
    final first = (await probe.getNextFrame()).image;
    final width = first.width;
    final height = first.height;
    first.dispose();
    probe.dispose();
    final longSide = width > height ? width : height;
    final ui.Codec codec;
    if (longSide > maxSide) {
      codec = width >= height ? await ui.instantiateImageCodec(bytes, targetWidth: maxSide) : await ui.instantiateImageCodec(bytes, targetHeight: maxSide);
    } else {
      codec = await ui.instantiateImageCodec(bytes);
    }
    final image = (await codec.getNextFrame()).image;
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    codec.dispose();
    if (data == null) return null;
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    return null;
  }
}
