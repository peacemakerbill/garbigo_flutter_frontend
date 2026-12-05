import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/calls/call_json.dart';

// Where the messenger service keeps files. Administrators only. The .env values apply until something is saved
// here, and a reset goes back to them.

/// What the .env file says for attachments, which "Use .env" goes back to.
class AttachmentsEnv {
  const AttachmentsEnv({
    this.mode = 'LOCAL',
    this.root = '',
    this.networkMountPath = '',
    this.networkDirectory = '',
    this.networkRequireMount = true,
  });

  final String mode;
  final String root;
  final String networkMountPath;
  final String networkDirectory;
  final bool networkRequireMount;

  factory AttachmentsEnv.fromJson(Map<String, dynamic> j) => AttachmentsEnv(
        mode: strOr(j['mode'], 'LOCAL'),
        root: strOr(j['root']),
        networkMountPath: strOr(j['networkMountPath']),
        networkDirectory: strOr(j['networkDirectory']),
        networkRequireMount: boolOr(j['networkRequireMount'], true),
      );
}

/// Where chat files, group photos and status media are saved.
class AttachmentsStorage {
  const AttachmentsStorage({
    this.source = 'ENV',
    this.mode = 'LOCAL',
    this.root = '',
    this.networkMountPath = '',
    this.networkDirectory = '',
    this.networkRequireMount = true,
    this.location = '',
    this.ready = true,
    this.problem,
    this.freeMb,
    this.env = const AttachmentsEnv(),
  });

  /// DASHBOARD when an administrator saved the values, ENV while the .env values apply.
  final String source;

  /// LOCAL (a folder on the server) or NETWORK (a share the server has mounted).
  final String mode;
  final String root;
  final String networkMountPath;
  final String networkDirectory;
  final bool networkRequireMount;

  /// The folder files are stored in right now, as the service sees it.
  final String location;
  final bool ready;
  final String? problem;
  final int? freeMb;
  final AttachmentsEnv env;

  bool get fromDashboard => source == 'DASHBOARD';
  bool get isNetwork => mode == 'NETWORK';

  factory AttachmentsStorage.fromJson(Map<String, dynamic> j) => AttachmentsStorage(
        source: strOr(j['source'], 'ENV'),
        mode: strOr(j['mode'], 'LOCAL'),
        root: strOr(j['root']),
        networkMountPath: strOr(j['networkMountPath']),
        networkDirectory: strOr(j['networkDirectory']),
        networkRequireMount: boolOr(j['networkRequireMount'], true),
        location: strOr(j['location']),
        ready: boolOr(j['ready'], true),
        problem: str(j['problem']),
        freeMb: intOrNull(j['freeMb']),
        env: AttachmentsEnv.fromJson(asMap(j['env'])),
      );
}

/// Where call recordings are saved.
class RecordingsStorage {
  const RecordingsStorage({
    this.source = 'ENV',
    this.mode = 'LOCAL',
    this.sharedFolder = '',
    this.subfolder = '',
    this.minFreeMb = 0,
    this.envMinFreeMb = 0,
    this.location = '',
    this.ready = true,
    this.problem,
    this.freeMb,
  });

  final String source;
  final String mode;

  /// The folder the recorder writes to, from .env. The recorder runs in Docker, so this is fixed by its mount.
  final String sharedFolder;

  /// The folder inside it that new recordings go to. Empty means the shared folder itself.
  final String subfolder;
  final int minFreeMb;
  final int envMinFreeMb;
  final String location;
  final bool ready;
  final String? problem;
  final int? freeMb;

  bool get fromDashboard => source == 'DASHBOARD';

  factory RecordingsStorage.fromJson(Map<String, dynamic> j) => RecordingsStorage(
        source: strOr(j['source'], 'ENV'),
        mode: strOr(j['mode'], 'LOCAL'),
        sharedFolder: strOr(j['sharedFolder']),
        subfolder: strOr(j['subfolder']),
        minFreeMb: intOr(j['minFreeMb']),
        envMinFreeMb: intOr(j['envMinFreeMb']),
        location: strOr(j['location']),
        ready: boolOr(j['ready'], true),
        problem: str(j['problem']),
        freeMb: intOrNull(j['freeMb']),
      );
}

class StorageSettings {
  const StorageSettings({
    this.allowedRoots = const <String>[],
    this.attachments = const AttachmentsStorage(),
    this.recordings = const RecordingsStorage(),
  });

  final List<String> allowedRoots;
  final AttachmentsStorage attachments;
  final RecordingsStorage recordings;

  /// Changes whenever something an administrator can edit changes, so the forms start again from the saved values.
  String get fingerprint =>
      '${attachments.source}|${attachments.location}|${attachments.mode}|${attachments.networkRequireMount}|'
      '${recordings.source}|${recordings.location}|${recordings.minFreeMb}';

  factory StorageSettings.fromJson(Map<String, dynamic> j) => StorageSettings(
        allowedRoots: stringList(j['allowedRoots']),
        attachments: AttachmentsStorage.fromJson(asMap(j['attachments'])),
        recordings: RecordingsStorage.fromJson(asMap(j['recordings'])),
      );
}

/// The answer to trying a folder without saving it.
class StorageCheck {
  const StorageCheck({required this.ok, this.problem, this.location, this.freeMb});

  final bool ok;
  final String? problem;
  final String? location;
  final int? freeMb;

  factory StorageCheck.fromJson(Map<String, dynamic> j) => StorageCheck(
        ok: boolOr(j['ok']),
        problem: str(j['problem']),
        location: str(j['location']),
        freeMb: intOrNull(j['freeMb']),
      );
}

class FolderEntry {
  const FolderEntry({required this.name, required this.path});

  final String name;
  final String path;

  factory FolderEntry.fromJson(Map<String, dynamic> j) => FolderEntry(name: strOr(j['name']), path: strOr(j['path']));
}

/// The folders inside a folder on the server. [top] is the list of folders an administrator may start from.
class FolderListing {
  const FolderListing({
    this.path = '',
    this.parent,
    this.top = false,
    this.exists = true,
    this.canCreate = false,
    this.writable = false,
    this.freeMb,
    this.truncated = false,
    this.folders = const <FolderEntry>[],
  });

  final String path;
  final String? parent;
  final bool top;
  final bool exists;
  final bool canCreate;
  final bool writable;
  final int? freeMb;
  final bool truncated;
  final List<FolderEntry> folders;

  factory FolderListing.fromJson(Map<String, dynamic> j) => FolderListing(
        path: strOr(j['path']),
        parent: j['parent'] == null ? null : strOr(j['parent']),
        top: boolOr(j['top']),
        exists: boolOr(j['exists'], true),
        canCreate: boolOr(j['canCreate']),
        writable: boolOr(j['writable']),
        freeMb: intOrNull(j['freeMb']),
        truncated: boolOr(j['truncated']),
        folders: mapList(j['folders']).map(FolderEntry.fromJson).toList(),
      );
}

class StorageRepository {
  StorageRepository(this._dio);

  final Dio _dio;

  static const String _base = '/api/storage-settings';

  Future<StorageSettings> settings() async => StorageSettings.fromJson(asMap((await _dio.get(_base)).data));

  /// The folders inside [path] on the server, or the folders that may be chosen when [path] is empty.
  Future<FolderListing> browse(String? path) async => FolderListing.fromJson(asMap((await _dio.get(
        '$_base/browse',
        queryParameters: <String, dynamic>{if (path != null && path.isNotEmpty) 'path': path},
      ))
          .data));

  Future<FolderListing> createFolder(String parent, String name) async => FolderListing.fromJson(
        asMap((await _dio.post('$_base/folders', data: <String, dynamic>{'parent': parent, 'name': name})).data),
      );

  Map<String, dynamic> _attachments(String mode, String root, String mount, String directory, bool requireMount) => <String, dynamic>{
        'mode': mode,
        'root': root,
        'networkMountPath': mount,
        'networkDirectory': directory,
        'networkRequireMount': requireMount,
      };

  Future<StorageCheck> checkAttachments(String mode, String root, String mount, String directory, bool requireMount) async =>
      StorageCheck.fromJson(asMap((await _dio.post(
        '$_base/attachments/check',
        data: _attachments(mode, root, mount, directory, requireMount),
      ))
          .data));

  Future<StorageSettings> saveAttachments(String mode, String root, String mount, String directory, bool requireMount) async =>
      StorageSettings.fromJson(asMap((await _dio.put(
        '$_base/attachments',
        data: _attachments(mode, root, mount, directory, requireMount),
      ))
          .data));

  Future<StorageSettings> resetAttachments() async => StorageSettings.fromJson(asMap((await _dio.delete('$_base/attachments')).data));

  Future<StorageCheck> checkRecordings(String subfolder, int minFreeMb) async => StorageCheck.fromJson(asMap((await _dio.post(
        '$_base/recordings/check',
        data: <String, dynamic>{'subfolder': subfolder, 'minFreeMb': minFreeMb},
      ))
          .data));

  Future<StorageSettings> saveRecordings(String subfolder, int minFreeMb) async => StorageSettings.fromJson(asMap((await _dio.put(
    '$_base/recordings',
    data: <String, dynamic>{'subfolder': subfolder, 'minFreeMb': minFreeMb},
  ))
      .data));

  Future<StorageSettings> resetRecordings() async => StorageSettings.fromJson(asMap((await _dio.delete('$_base/recordings')).data));
}

final storageRepositoryProvider = Provider<StorageRepository>((ref) => StorageRepository(ref.watch(messengerDioProvider)));

final storageSettingsProvider = FutureProvider.autoDispose<StorageSettings>((ref) => ref.watch(storageRepositoryProvider).settings());
