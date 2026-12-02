import 'package:flutter_test/flutter_test.dart';
import 'package:bluetune/features/player/domain/music_track.dart';

void main() {
  test('Jamendo track maps metadata safely', () {
    final track = MusicTrack.fromJamendo({
      'id': 42,
      'name': 'Open Sky',
      'artist_name': 'Example Artist',
      'audio': 'https://example.org/audio.mp3',
      'duration': 125,
    });
    expect(track.id, '42');
    expect(track.title, 'Open Sky');
    expect(track.artist, 'Example Artist');
    expect(track.duration, const Duration(seconds: 125));
  });
}
