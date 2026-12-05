import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:material_ui/material_ui.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "3:05 PM".
String hm(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
}

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// The time a chat list row shows: the clock today, "Yesterday", or the date.
String listClock(DateTime? at) {
  if (at == null) return '';
  final now = DateTime.now();
  if (sameDay(at, now)) return hm(at);
  if (sameDay(at, now.subtract(const Duration(days: 1)))) return 'Yesterday';
  return '${at.day} ${_months[at.month - 1]}';
}

/// The heading between days inside a conversation.
String dayHeading(DateTime at) {
  final now = DateTime.now();
  if (sameDay(at, now)) return 'Today';
  if (sameDay(at, now.subtract(const Duration(days: 1)))) return 'Yesterday';
  return '${at.day} ${_months[at.month - 1]} ${at.year}';
}

/// "Online", "last seen today at 3:05 PM" and so on.
String presenceLine(bool online, DateTime? lastSeen) {
  if (online) return 'Online';
  if (lastSeen == null) return '';
  final now = DateTime.now();
  if (sameDay(lastSeen, now)) return 'last seen today at ${hm(lastSeen)}';
  if (sameDay(lastSeen, now.subtract(const Duration(days: 1)))) return 'last seen yesterday at ${hm(lastSeen)}';
  return 'last seen ${lastSeen.day} ${_months[lastSeen.month - 1]}';
}

String sizeLabel(int? bytes) {
  if (bytes == null || bytes <= 0) return '';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// The file extension in lower case, or an empty string.
String extensionOf(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

bool isImageName(String name) => const {'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp'}.contains(extensionOf(name));

IconData iconForFile(String name, {String? mime}) {
  final ext = extensionOf(name);
  if ((mime ?? '').startsWith('image/') || isImageName(name)) return Icons.image_outlined;
  if ((mime ?? '').startsWith('video/') || const {'mp4', 'mov', 'mkv', 'webm', 'avi'}.contains(ext)) return Icons.movie_outlined;
  if ((mime ?? '').startsWith('audio/') || const {'mp3', 'wav', 'm4a', 'ogg', 'aac'}.contains(ext)) return Icons.audiotrack_outlined;
  return switch (ext) {
    'pdf' => Icons.picture_as_pdf_outlined,
    'doc' || 'docx' || 'odt' || 'rtf' || 'txt' => Icons.description_outlined,
    'xls' || 'xlsx' || 'csv' || 'ods' => Icons.table_chart_outlined,
    'ppt' || 'pptx' || 'odp' => Icons.slideshow_outlined,
    'zip' || 'rar' || '7z' || 'tar' || 'gz' => Icons.folder_zip_outlined,
    _ => Icons.insert_drive_file_outlined,
  };
}

class ChatAvatar extends StatelessWidget {
  const ChatAvatar({super.key, required this.name, this.photo, this.online = false, this.radius = 22});

  final String name;
  final String? photo;
  final bool online;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final has = photo != null && photo!.isNotEmpty;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: p.primarySoft,
          foregroundImage: has ? NetworkImage(photo!) : null,
          onForegroundImageError: has ? (_, __) {} : null,
          child: Text(initialsOf(name), style: TextStyle(color: p.primary, fontWeight: FontWeight.w800, fontSize: radius * 0.7)),
        ),
        if (online)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: radius * 0.5,
              height: radius * 0.5,
              decoration: BoxDecoration(color: p.success, shape: BoxShape.circle, border: Border.all(color: p.surface, width: 2)),
            ),
          ),
      ],
    );
  }
}

/// One tick when sent, two when delivered, two in colour when read.
class StatusTicks extends StatelessWidget {
  const StatusTicks({super.key, required this.status, required this.color, this.readColor, this.size = 15});

  final String status;
  final Color color;
  final Color? readColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case 'SENDING':
        return Icon(Icons.schedule, size: size - 2, color: color);
      case 'FAILED':
        return Icon(Icons.error_outline, size: size, color: context.palette.danger);
      case 'DELIVERED':
        return Icon(Icons.done_all, size: size, color: color);
      case 'READ':
        return Icon(Icons.done_all, size: size, color: readColor ?? context.palette.secondary);
      default:
        return Icon(Icons.done, size: size, color: color);
    }
  }
}
