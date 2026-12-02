import 'package:on_audio_query/on_audio_query.dart';
import '../../player/domain/music_track.dart';

class LocalMusicScanner {
  final OnAudioQuery _query = OnAudioQuery();

  Future<List<MusicTrack>> scan() async {
    final granted = await _query.permissionsStatus();
    if (!granted) {
      final requested = await _query.permissionsRequest();
      if (!requested) return const [];
    }
    final songs = await _query.querySongs();
    return songs.map((song) => MusicTrack(
      id: 'local-' + song.id.toString(),
      title: song.title,
      artist: song.artist ?? 'Unknown artist',
      album: song.album ?? '',
      streamUrl: song.uri ?? '',
      localPath: song.data,
      duration: Duration(milliseconds: song.duration ?? 0),
    )).where((track) => track.streamUrl.isNotEmpty).toList(growable: false);
  }
}
