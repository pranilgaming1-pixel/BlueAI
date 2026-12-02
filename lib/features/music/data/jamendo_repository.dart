import 'package:dio/dio.dart';
import '../../player/domain/music_track.dart';
import '../domain/music_repository.dart';

class JamendoRepository implements MusicRepository {
  JamendoRepository(this._dio, this._clientId);
  final Dio _dio;
  final String _clientId;

  bool get configured => _clientId.isNotEmpty;

  Future<List<MusicTrack>> _request(Map<String, dynamic> params) async {
    if (!configured) return const [];
    final response = await _dio.get<Map<String, dynamic>>(
      'https://api.jamendo.com/v3.0/tracks/',
      queryParameters: {
        'client_id': _clientId,
        'format': 'json',
        'limit': params.remove('limit') ?? 30,
        'audioformat': 'mp32',
        'include': 'musicinfo',
        ...params,
      },
    );
    final results = response.data?['results'];
    if (results is! List) return const [];
    return results
        .whereType<Map<String, dynamic>>()
        .map(MusicTrack.fromJamendo)
        .where((track) => track.streamUrl.startsWith('https://'))
        .toList(growable: false);
  }

  @override
  Future<List<MusicTrack>> searchTracks(String query, {int limit = 30}) =>
      _request({'namesearch': query.trim(), 'limit': limit});

  @override
  Future<List<MusicTrack>> getFeaturedTracks({int limit = 20}) =>
      _request({'order': 'popularity_total', 'limit': limit});
}
