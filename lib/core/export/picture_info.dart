import 'dart:typed_data';

/// What the export builders need to know about a PNG or JPEG picture: its kind and its size in pixels.
class PictureInfo {
  const PictureInfo(this.kind, this.width, this.height);

  /// "png" or "jpeg".
  final String kind;
  final int width;
  final int height;

  String get extension => kind == 'png' ? 'png' : 'jpeg';
  String get mime => kind == 'png' ? 'image/png' : 'image/jpeg';

  double get aspect => height == 0 ? 1 : width / height;

  /// The picture's size when it must fit in [maxWidth] by [maxHeight] and keep its shape.
  (double, double) fit(double maxWidth, double maxHeight) {
    if (width == 0 || height == 0) return (maxWidth, maxHeight);
    final scale = [maxWidth / width, maxHeight / height].reduce((a, b) => a < b ? a : b);
    return (width * scale, height * scale);
  }
}

/// Reads the header of a PNG or JPEG. Null for anything else, or a file that is cut short.
PictureInfo? readPictureInfo(Uint8List b) {
  if (b.length > 24 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
    final d = ByteData.sublistView(b);
    return PictureInfo('png', d.getUint32(16, Endian.big), d.getUint32(20, Endian.big));
  }
  if (b.length > 4 && b[0] == 0xFF && b[1] == 0xD8) {
    var i = 2;
    while (i + 9 < b.length) {
      if (b[i] != 0xFF) {
        i++;
        continue;
      }
      final marker = b[i + 1];
      if (marker == 0xFF) {
        i++;
        continue;
      }
      if (marker == 0xD8 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
        i += 2;
        continue;
      }
      final length = (b[i + 2] << 8) | b[i + 3];
      final isFrame = marker >= 0xC0 && marker <= 0xCF && marker != 0xC4 && marker != 0xC8 && marker != 0xCC;
      if (isFrame) {
        final height = (b[i + 5] << 8) | b[i + 6];
        final width = (b[i + 7] << 8) | b[i + 8];
        return PictureInfo('jpeg', width, height);
      }
      i += 2 + length;
    }
  }
  return null;
}
