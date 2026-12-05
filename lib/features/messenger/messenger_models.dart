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
  const ChatPerson({
    required this.id,
    required this.name,
    this.photo,
    this.online = false,
    this.lastSeen,
    this.fullName = '',
    this.username = '',
    this.email = '',
  });

  factory ChatPerson.fromJson(Map<String, dynamic> j) {
    final display = _s(j['displayName']);
    final full = '${_s(j['firstName'])} ${_s(j['lastName'])}'.trim();
    return ChatPerson(
      id: _s(j['id']),
      name: display.isNotEmpty ? display : (full.isNotEmpty ? full : (_s(j['username']).isNotEmpty ? _s(j['username']) : _s(j['email']))),
      photo: _s(j['profilePictureUrl']).isEmpty ? null : _s(j['profilePictureUrl']),
      online: j['online'] == true,
      lastSeen: _t(j['lastSeen']),
      fullName: full,
      username: _s(j['username']),
      email: _s(j['email']),
    );
  }

  final String id;
  final String name;
  final String? photo;
  final bool online;
  final DateTime? lastSeen;
  final String fullName;
  final String username;
  final String email;

  /// The name written after the @ when this person is tagged: the full name when there is one.
  String get tagName => fullName.isNotEmpty ? fullName : name;

  /// Every spelling a tag of this person could have in a message, so older messages still show as tags.
  List<String> get aliases => <String>{tagName, name, fullName, username}.where((e) => e.isNotEmpty).toList();

  /// How well [needle] fits this person while someone types a tag: 0 is no match, higher is better. It looks at the
  /// name, the full name, each word of the name, the username and the email.
  int matchScore(String needle) {
    final n = needle.trim().toLowerCase();
    if (n.isEmpty) return 1;
    final names = <String>{tagName.toLowerCase(), name.toLowerCase(), fullName.toLowerCase()}..remove('');
    final user = username.toLowerCase();
    final mail = email.toLowerCase();
    var best = 0;
    for (final x in names) {
      if (x.startsWith(n)) best = best < 6 ? 6 : best;
      if (x.split(RegExp(r'\s+')).any((w) => w.startsWith(n))) best = best < 5 ? 5 : best;
      if (x.contains(n)) best = best < 2 ? 2 : best;
    }
    if (user.isNotEmpty) {
      if (user == n) best = 7;
      if (user.startsWith(n)) best = best < 6 ? 6 : best;
      if (user.contains(n)) best = best < 3 ? 3 : best;
    }
    if (mail.isNotEmpty) {
      if (mail.startsWith(n)) best = best < 4 ? 4 : best;
      if (mail.contains(n)) best = best < 1 ? 1 : best;
    }
    return best;
  }

  /// The grey line under the name in the tag list: the @username, and the email when that is what was typed.
  String hint(String needle) {
    final n = needle.trim().toLowerCase();
    final parts = <String>[
      if (username.isNotEmpty) '@$username',
      if (email.isNotEmpty && n.isNotEmpty && email.toLowerCase().contains(n) && !username.toLowerCase().contains(n)) email,
    ];
    return parts.join('  ·  ');
  }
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

/// The message a reply points at, shown as a small quote above the reply.
class ReplyRef {
  const ReplyRef({required this.messageId, required this.senderId, required this.senderName, required this.content, required this.type});

  factory ReplyRef.fromJson(Map<String, dynamic> j) => ReplyRef(
        messageId: _s(j['messageId']),
        senderId: _s(j['senderId']),
        senderName: _s(j['senderName']),
        content: _s(j['content']),
        type: _s(j['messageType']).isEmpty ? 'TEXT' : _s(j['messageType']),
      );

  final String messageId;
  final String senderId;
  final String senderName;
  final String content;
  final String type;
}

/// The line a call leaves in a chat.
class CallLine {
  const CallLine({
    required this.video,
    required this.status,
    required this.seconds,
    required this.initiatorId,
    this.callId = '',
    this.initiatorName = '',
    this.participants = 0,
  });

  factory CallLine.fromJson(Map<String, dynamic> j) => CallLine(
        video: _s(j['type']).toUpperCase().contains('VIDEO'),
        status: _s(j['status']),
        seconds: (j['durationSeconds'] as num?)?.toInt() ?? 0,
        initiatorId: _s(j['initiatorId']),
        callId: _s(j['callId']),
        initiatorName: _s(j['initiatorName']),
        participants: (j['participantCount'] as num?)?.toInt() ?? 0,
      );

  final bool video;
  final String status;
  final int seconds;
  final String initiatorId;
  final String callId;
  final String initiatorName;
  final int participants;

  /// True while the call can still be joined.
  bool get isOpen => const {'RINGING', 'ACTIVE', 'WAITING'}.contains(status.toUpperCase());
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
    this.senderPhoto,
    this.mediaUrl,
    this.fileName,
    this.fileSize,
    this.mimeType,
    this.attachmentId,
    this.location,
    this.call,
    this.deleted = false,
    this.readBy = const [],
    this.status = 'SENT',
    this.replyTo,
    this.mentionedUserIds = const [],
    this.mentionAll = false,
    this.reactions = const {},
    this.editedAt,
    this.editableUntil,
  });

  factory ChatMessageModel.fromJson(Map<String, dynamic> j) {
    final reactions = <String, List<String>>{};
    if (j['reactions'] is Map) {
      (j['reactions'] as Map).forEach((k, v) {
        if (v is List && v.isNotEmpty) reactions[k.toString()] = v.map((e) => e.toString()).toList();
      });
    }
    return ChatMessageModel(
      id: _s(j['id']),
      chatId: _s(j['chatId']),
      senderId: _s(j['senderId']),
      senderName: _s(j['senderName']),
      senderPhoto: _s(j['senderProfilePic']).isEmpty ? null : _s(j['senderProfilePic']),
      type: _s(j['messageType']).isEmpty ? 'TEXT' : _s(j['messageType']),
      content: _s(j['content']),
      mediaUrl: _s(j['mediaUrl']).isEmpty ? null : _s(j['mediaUrl']),
      fileName: _s(j['fileName']).isEmpty ? null : _s(j['fileName']),
      fileSize: (j['fileSize'] as num?)?.toInt(),
      mimeType: _s(j['mimeType']).isEmpty ? null : _s(j['mimeType']),
      attachmentId: _s(j['attachmentId']).isEmpty ? null : _s(j['attachmentId']),
      createdAt: _t(j['createdAt']) ?? DateTime.now(),
      location: j['location'] is Map ? SharedLocation.fromJson(Map<String, dynamic>.from(j['location'] as Map)) : null,
      call: j['call'] is Map ? CallLine.fromJson(Map<String, dynamic>.from(j['call'] as Map)) : null,
      deleted: j['isDeleted'] == true || j['deleted'] == true || j['isDeletedForEveryone'] == true || j['deletedForEveryone'] == true,
      readBy: (j['readBy'] as List? ?? const []).map((e) => e.toString()).toList(),
      status: _s(j['status']).isEmpty ? 'SENT' : _s(j['status']),
      replyTo: j['replyPreview'] is Map ? ReplyRef.fromJson(Map<String, dynamic>.from(j['replyPreview'] as Map)) : null,
      mentionedUserIds: (j['mentionedUserIds'] as List? ?? const []).map((e) => e.toString()).toList(),
      mentionAll: j['mentionAll'] == true,
      reactions: reactions,
      editedAt: _t(j['editedAt']),
      editableUntil: _t(j['editableUntil']),
    );
  }

  final String id;
  final String chatId;
  final String senderId;
  final String senderName;
  final String? senderPhoto;
  final String type;
  final String content;
  final String? mediaUrl;
  final String? fileName;
  final int? fileSize;
  final String? mimeType;
  final String? attachmentId;
  final DateTime createdAt;
  final SharedLocation? location;
  final CallLine? call;
  final bool deleted;
  final List<String> readBy;

  /// SENDING, SENT, DELIVERED, READ or FAILED.
  final String status;
  final ReplyRef? replyTo;
  final List<String> mentionedUserIds;
  final bool mentionAll;

  /// Emoji to the ids of the people who used it.
  final Map<String, List<String>> reactions;
  final DateTime? editedAt;
  final DateTime? editableUntil;

  bool get isLocation => type == 'LOCATION' && location != null;
  bool get isCall => type == 'CALL';
  bool get isFile => !deleted && (attachmentId != null || mediaUrl != null) && const {'IMAGE', 'VIDEO', 'DOCUMENT', 'VOICE'}.contains(type);
  bool get canEditNow => editableUntil != null && editableUntil!.isAfter(DateTime.now()) && !deleted && type == 'TEXT';

  ChatMessageModel copyWith({
    SharedLocation? location,
    Map<String, List<String>>? reactions,
    String? status,
    List<String>? readBy,
    bool? deleted,
    String? content,
  }) =>
      ChatMessageModel(
        id: id,
        chatId: chatId,
        senderId: senderId,
        senderName: senderName,
        senderPhoto: senderPhoto,
        type: type,
        content: content ?? this.content,
        createdAt: createdAt,
        mediaUrl: mediaUrl,
        fileName: fileName,
        fileSize: fileSize,
        mimeType: mimeType,
        attachmentId: attachmentId,
        location: location ?? this.location,
        call: call,
        deleted: deleted ?? this.deleted,
        readBy: readBy ?? this.readBy,
        status: status ?? this.status,
        replyTo: replyTo,
        mentionedUserIds: mentionedUserIds,
        mentionAll: mentionAll,
        reactions: reactions ?? this.reactions,
        editedAt: editedAt,
        editableUntil: editableUntil,
      );

  ChatMessageModel withLocation(SharedLocation next) => copyWith(location: next);

  /// A short line for a chat list row or a reply quote.
  String get preview {
    if (deleted) return 'This message was deleted';
    return switch (type) {
      'LOCATION' => 'Shared a location',
      'IMAGE' => content.isEmpty ? 'Photo' : 'Photo: $content',
      'VIDEO' => content.isEmpty ? 'Video' : 'Video: $content',
      'VOICE' => 'Voice note',
      'DOCUMENT' => (fileName ?? '').isNotEmpty ? fileName! : (content.isEmpty ? 'Document' : content),
      'CALL' => (call?.video ?? false) ? 'Video call' : 'Voice call',
      _ => content,
    };
  }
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
    this.markedUnread = false,
    this.lastSenderId = '',
    this.lastSenderName = '',
    this.lastStatus = '',
    this.lastSeen,
  });

  factory ChatSummary.fromJson(Map<String, dynamic> j) {
    final group = _s(j['chatType']) == 'GROUP';
    final other = j['otherUser'] is Map ? ChatPerson.fromJson(Map<String, dynamic>.from(j['otherUser'] as Map)) : null;
    final last = j['lastMessage'] is Map ? ChatMessageModel.fromJson(Map<String, dynamic>.from(j['lastMessage'] as Map)) : null;
    return ChatSummary(
      id: _s(j['id']),
      title: group ? (_s(j['groupName']).isEmpty ? 'Group' : _s(j['groupName'])) : (other?.name ?? 'Chat'),
      photo: group ? (_s(j['groupPhotoUrl']).isEmpty ? null : _s(j['groupPhotoUrl'])) : other?.photo,
      otherUserId: other?.id,
      online: other?.online ?? false,
      unread: (j['unreadCount'] as num?)?.toInt() ?? 0,
      preview: last?.preview ?? '',
      at: _t(j['lastMessageAt']) ?? last?.createdAt,
      isGroup: group,
      groupId: _s(j['groupId']).isEmpty ? null : _s(j['groupId']),
      memberCount: (j['memberCount'] as num?)?.toInt() ?? 0,
      markedUnread: j['markedUnread'] == true,
      lastSenderId: last?.senderId ?? '',
      lastSenderName: last?.senderName ?? '',
      lastStatus: last?.status ?? '',
      lastSeen: other?.lastSeen,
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
  final bool markedUnread;
  final String lastSenderId;
  final String lastSenderName;
  final String lastStatus;
  final DateTime? lastSeen;

  /// True when the row should show the unread badge, either from real unread messages or a hand set flag.
  bool get isUnread => unread > 0 || markedUnread;

  ChatSummary copyWith({int? unread, bool? markedUnread, String? preview, DateTime? at, String? lastSenderId, String? lastSenderName, String? lastStatus}) =>
      ChatSummary(
        id: id,
        title: title,
        photo: photo,
        otherUserId: otherUserId,
        online: online,
        unread: unread ?? this.unread,
        preview: preview ?? this.preview,
        at: at ?? this.at,
        isGroup: isGroup,
        groupId: groupId,
        memberCount: memberCount,
        markedUnread: markedUnread ?? this.markedUnread,
        lastSenderId: lastSenderId ?? this.lastSenderId,
        lastSenderName: lastSenderName ?? this.lastSenderName,
        lastStatus: lastStatus ?? this.lastStatus,
        lastSeen: lastSeen,
      );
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
