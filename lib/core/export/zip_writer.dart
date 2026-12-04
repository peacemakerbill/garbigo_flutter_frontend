import 'dart:convert';
import 'dart:typed_data';

/// Writes a zip file with the files stored as they are, which is what Word and Excel files need. Works in the browser too,
/// because it uses no compression library.
class ZipWriter {
  final List<_ZipEntry> _entries = <_ZipEntry>[];

  /// Adds a file. Text is written as UTF-8.
  void addText(String name, String text) => addBytes(name, utf8.encode(text));

  void addBytes(String name, List<int> data) {
    _entries.add(_ZipEntry(name, Uint8List.fromList(data)));
  }

  Uint8List build() {
    final out = BytesBuilder(copy: false);
    final central = BytesBuilder(copy: false);
    final now = DateTime.now();
    final dosTime = (now.hour << 11) | (now.minute << 5) | (now.second ~/ 2);
    final dosDate = (((now.year - 1980).clamp(0, 127)) << 9) | (now.month << 5) | now.day;

    var offset = 0;
    for (final e in _entries) {
      final name = utf8.encode(e.name);
      final crc = _crc32(e.data);

      final local = ByteData(30);
      local.setUint32(0, 0x04034b50, Endian.little);
      local.setUint16(4, 20, Endian.little);
      local.setUint16(6, 0x0800, Endian.little);
      local.setUint16(8, 0, Endian.little);
      local.setUint16(10, dosTime, Endian.little);
      local.setUint16(12, dosDate, Endian.little);
      local.setUint32(14, crc, Endian.little);
      local.setUint32(18, e.data.length, Endian.little);
      local.setUint32(22, e.data.length, Endian.little);
      local.setUint16(26, name.length, Endian.little);
      local.setUint16(28, 0, Endian.little);
      out.add(local.buffer.asUint8List());
      out.add(name);
      out.add(e.data);

      final entry = ByteData(46);
      entry.setUint32(0, 0x02014b50, Endian.little);
      entry.setUint16(4, 20, Endian.little);
      entry.setUint16(6, 20, Endian.little);
      entry.setUint16(8, 0x0800, Endian.little);
      entry.setUint16(10, 0, Endian.little);
      entry.setUint16(12, dosTime, Endian.little);
      entry.setUint16(14, dosDate, Endian.little);
      entry.setUint32(16, crc, Endian.little);
      entry.setUint32(20, e.data.length, Endian.little);
      entry.setUint32(24, e.data.length, Endian.little);
      entry.setUint16(28, name.length, Endian.little);
      entry.setUint16(30, 0, Endian.little);
      entry.setUint16(32, 0, Endian.little);
      entry.setUint16(34, 0, Endian.little);
      entry.setUint16(36, 0, Endian.little);
      entry.setUint32(38, 0, Endian.little);
      entry.setUint32(42, offset, Endian.little);
      central.add(entry.buffer.asUint8List());
      central.add(name);

      offset += 30 + name.length + e.data.length;
    }

    final centralBytes = central.takeBytes();
    out.add(centralBytes);
    final end = ByteData(22);
    end.setUint32(0, 0x06054b50, Endian.little);
    end.setUint16(4, 0, Endian.little);
    end.setUint16(6, 0, Endian.little);
    end.setUint16(8, _entries.length, Endian.little);
    end.setUint16(10, _entries.length, Endian.little);
    end.setUint32(12, centralBytes.length, Endian.little);
    end.setUint32(16, offset, Endian.little);
    end.setUint16(20, 0, Endian.little);
    out.add(end.buffer.asUint8List());
    return out.takeBytes();
  }
}

class _ZipEntry {
  _ZipEntry(this.name, this.data);

  final String name;
  final Uint8List data;
}

final List<int> _crcTable = _makeTable();

List<int> _makeTable() {
  final table = List<int>.filled(256, 0);
  for (var n = 0; n < 256; n++) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1);
    }
    table[n] = c;
  }
  return table;
}

int _crc32(Uint8List data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}
