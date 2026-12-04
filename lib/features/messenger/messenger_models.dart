import 'package:latlong2/latlong.dart';

String _s(dynamic v) => v == null ? '' : v.toString();
double? _d(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
DateTime? _t(dynamic v) {
  if (v is! String || v.isEmpty) return null;
  // The server sends local date times without a zone. Treat them as UTC, like the rest of the platform.
  final hasZone = v.endsWith('Z') || RegExp(r'[+-]\d\d:\d\d$').hasMatch(v);
  return DateTime.tryParse(hasZone ? v : '${v}Z')?.toLocal();
}

class ChatPerson {
  const ChatPerson({required this.id, required this.name, this.photo, this.online = false, this.lastSeen});

  factory ChatPerson.fromJson(Map<String, dynamic> j) {
    final display = _s(j['displayName']);
    final full = '${_s(j['firstName'])} ${_s(j['lastName'])}'.trim();
    return ChatPerson(
      id: _s(j['id']),
      name: display.isNotEmpty ? display : (full.isNotEmpty ? full : (_s(j['username']).isNotEmpty ? _s(j['username']) : _s(j['email']))),
      photo: _s(j['profilePictureUrl']).isEmpty ? null : _s(j['profilePictureUrl']),
      online: j['online'] == true,
      lastSeen: _t(j['lastSeen']),
    );
  }

  final String id;
  final String name;
  final String? photo;
  final bool online;
  final DateTime? lastSeen;
}

class SharedLocation {
  const SharedLocation({
    required this.point,
    this.label = '',
    this.address = '',
    this.live = false,
    this.active = false,
    this.secondsLeft,
    this.updatedSecondsAgo,
  });

  factory SharedLocation.fromJson(Map<String, dynamic> j) => SharedLocation(
        point: LatLng(_d(j['latitude']) ?? 0, _d(j['longitude']) ?? 0),
        label: _s(j['label']),
        address: _s(j['address']),
        live: j['live'] == true,
        active: j['active'] == true,
        secondsLeft: (j['secondsLeft'] as num?)?.toInt(),
        updatedSecondsAgo: (j['updatedSecondsAgo'] as num?)?.toInt(),
      );

  final LatLng point;
  final String label;
  final String address;
  final bool live;
  final bool active;
  final int? secondsLeft;
  final int? updatedSecondsAgo;
}

class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.type,
    required this.content,
    required this.createdAt,
    this.mediaUrl,
    this.location,
    this.deleted = false,
    this.readBy = const [],
  });

  factory ChatMessageModel.fromJson(Map<String, dynamic> j) => ChatMessageModel(
        id: _s(j['id']),
        chatId: _s(j['chatId']),
        senderId: _s(j['senderId']),
        senderName: _s(j['senderName']),
        type: _s(j['messageType']).isEmpty ? 'TEXT' : _s(j['messageType']),
        content: _s(j['content']),
        mediaUrl: _s(j['mediaUrl']).isEmpty ? null : _s(j['mediaUrl']),
        createdAt: _t(j['createdAt']) ?? DateTime.now(),
        location: j['location'] is Map ? SharedLocation.fromJson(Map<String, dynamic>.from(j['location'] as Map)) : null,
        deleted: j['isDeleted'] == true || j['deleted'] == true || j['isDeletedForEveryone'] == true || j['deletedForEveryone'] == true,
        readBy: (j['readBy'] as List? ?? const []).map((e) => e.toString()).toList(),
      );

  final String id;
  final String chatId;
  final String senderId;
  final String senderName;
  final String type;
  final String content;
  final String? mediaUrl;
  final DateTime createdAt;
  final SharedLocation? location;
  final bool deleted;
  final List<String> readBy;

  bool get isLocation => type == 'LOCATION' && location != null;

  ChatMessageModel withLocation(SharedLocation next) => ChatMessageModel(
        id: id,
        chatId: chatId,
        senderId: senderId,
        senderName: senderName,
        type: type,
        content: content,
        createdAt: createdAt,
        mediaUrl: mediaUrl,
        location: next,
        deleted: deleted,
        readBy: readBy,
      );
}

class ChatSummary {
  const ChatSummary({
    required this.id,
    required this.title,
    required this.unread,
    this.photo,
    this.otherUserId,
    this.online = false,
    this.preview = '',
    this.at,
    this.isGroup = false,
    this.groupId,
    this.memberCount = 0,
  });

  factory ChatSummary.fromJson(Map<String, dynamic> j) {
    final group = _s(j['chatType']) == 'GROUP';
    final other = j['otherUser'] is Map ? ChatPerson.fromJson(Map<String, dynamic>.from(j['otherUser'] as Map)) : null;
    final last = j['lastMessage'] is Map ? ChatMessageModel.fromJson(Map<String, dynamic>.from(j['lastMessage'] as Map)) : null;
    var preview = '';
    if (last != null) {
      preview = last.deleted
          ? 'This message was deleted'
          : switch (last.type) {
              'LOCATION' => 'Shared a location',
              'IMAGE' => 'Photo',
              'VIDEO' => 'Video',
              'VOICE' => 'Voice note',
              'DOCUMENT' => 'Document',
              'CALL' => 'Call',
              _ => last.content,
            };
    }
    return ChatSummary(
      id: _s(j['id']),
      title: group ? (_s(j['groupName']).isEmpty ? 'Group' : _s(j['groupName'])) : (other?.name ?? 'Chat'),
      photo: group ? (_s(j['groupPhotoUrl']).isEmpty ? null : _s(j['groupPhotoUrl'])) : other?.photo,
      otherUserId: other?.id,
      online: other?.online ?? false,
      unread: (j['unreadCount'] as num?)?.toInt() ?? 0,
      preview: preview,
      at: _t(j['lastMessageAt']) ?? last?.createdAt,
      isGroup: group,
      groupId: _s(j['groupId']).isEmpty ? null : _s(j['groupId']),
      memberCount: (j['memberCount'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String title;
  final String? photo;
  final String? otherUserId;
  final bool online;
  final int unread;
  final String preview;
  final DateTime? at;
  final bool isGroup;
  final String? groupId;
  final int memberCount;
}


/// One person in a group, with what they may do.
class GroupMember {
  const GroupMember({required this.person, required this.role});

  factory GroupMember.fromJson(Map<String, dynamic> j) =>
      GroupMember(person: ChatPerson.fromJson(j), role: _s(j['role']).isEmpty ? 'MEMBER' : _s(j['role']));

  final ChatPerson person;

  /// OWNER, ADMIN or MEMBER.
  final String role;

  bool get isOwner => role == 'OWNER';
  bool get isAdmin => role == 'ADMIN' || role == 'OWNER';
}

/// A group with its chat and the people in it.
class GroupDetails {
  const GroupDetails({
    required this.id,
    required this.chatId,
    required this.name,
    required this.description,
    required this.adminId,
    required this.members,
    this.photo,
    this.createdAt,
  });

  factory GroupDetails.fromJson(Map<String, dynamic> j) => GroupDetails(
        id: _s(j['id']),
        chatId: _s(j['chatId']),
        name: _s(j['name']),
        description: _s(j['description']),
        adminId: _s(j['adminId']),
        photo: _s(j['groupPhotoUrl']).isEmpty ? null : _s(j['groupPhotoUrl']),
        createdAt: _t(j['createdAt']),
        members: (j['members'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => GroupMember.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );

  final String id;
  final String chatId;
  final String name;
  final String description;
  final String adminId;
  final String? photo;
  final DateTime? createdAt;
  final List<GroupMember> members;

  GroupMember? memberOf(String userId) {
    for (final m in members) {
      if (m.person.id == userId) return m;
    }
    return null;
  }
}
