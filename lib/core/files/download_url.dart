import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/applications/file_save.dart';
import 'package:url_launcher/url_launcher.dart';

/// The biggest file that is held in memory to be written through the Save dialog. A larger one is handed to the browser,
/// which streams it to disk without using the app's memory.
const int _largestInMemory = 150 * 1024 * 1024;

/// Downloads a file from a link and asks the person where to save it, with the same Save dialog the rest of the app uses.
///
/// The links of chat files and call recordings are signed, so no sign in is needed to fetch them. If the file cannot be
/// fetched here (a network problem, or the browser refusing a cross site request on the web), or it is very large, the
/// link is opened outside the app instead, which downloads it too, so a download never ends in an error for the person.
Future<void> downloadUrlAs(String? url, String fileName, {int? sizeBytes}) async {
  if (url == null || url.isEmpty) {
    Toaster.error('This file is not available.');
    return;
  }
  if (sizeBytes != null && sizeBytes > _largestInMemory) {
    await _openOutside(url);
    return;
  }
  final Uint8List bytes;
  try {
    if ((sizeBytes ?? 0) > 3 * 1024 * 1024) Toaster.info('Downloading $fileName');
    final response = await Dio().get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes, receiveTimeout: const Duration(minutes: 10)),
    );
    bytes = Uint8List.fromList(response.data ?? const <int>[]);
  } catch (e) {
    debugPrint('Could not fetch $fileName here, opening the link instead: $e');
    await _openOutside(url);
    return;
  }
  if (bytes.isEmpty) {
    Toaster.error('That file is empty.');
    return;
  }
  try {
    final saved = await saveBytesAs(fileName, bytes);
    if (saved) Toaster.success('$fileName is saved.');
  } catch (e) {
    Toaster.error('Could not save the file. $e');
  }
}

Future<void> _openOutside(String url) async {
  try {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok) Toaster.error('Could not open the file.');
  } catch (_) {
    Toaster.error('Could not open the file.');
  }
}
