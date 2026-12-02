import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../player/domain/music_track.dart';

class DownloadManager {
  DownloadManager(this._dio);
  final Dio _dio;

  Future<File> download(
    MusicTrack track, {
    required void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  }) async {
    if (!track.streamUrl.startsWith('https://')) {
      throw ArgumentError('Only secure HTTPS audio URLs can be downloaded.');
    }
    final root = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(root.path, 'music'));
    await folder.create(recursive: true);
    final safeId = track.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final destination = File(p.join(folder.path, safeId + '.audio'));
    final temporary = File(destination.path + '.part');
    try {
      await _dio.download(
        track.streamUrl,
        temporary.path,
        cancelToken: cancelToken,
        onReceiveProgress: onProgress,
        options: Options(receiveTimeout: const Duration(minutes: 5)),
      );
      if (!await temporary.exists() || await temporary.length() == 0) {
        throw const FormatException('The downloaded audio file is empty.');
      }
      if (await destination.exists()) await destination.delete();
      return await temporary.rename(destination.path);
    } catch (_) {
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    }
  }
}
