import '../../player/domain/music_track.dart';

abstract interface class MusicRepository {
  Future<List<MusicTrack>> searchTracks(String query, {int limit = 30});
  Future<List<MusicTrack>> getFeaturedTracks({int limit = 20});
}
