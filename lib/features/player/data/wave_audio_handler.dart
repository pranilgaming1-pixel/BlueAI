import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import '../domain/music_track.dart';

class WaveAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final AudioPlayer _player = AudioPlayer();

  WaveAudioHandler() {
    _player.playbackEventStream.listen((event) {
      playbackState.add(playbackState.value.copyWith(
        controls: [
          if (_player.hasPrevious) MediaControl.skipToPrevious,
          _player.playing ? MediaControl.pause : MediaControl.play,
          if (_player.hasNext) MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player.processingState]!,
        playing: _player.playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: event.currentIndex,
      ));
    });
    _player.currentIndexStream.listen((index) {
      if (index != null && index < queue.value.length) mediaItem.add(queue.value[index]);
    });
  }

  MediaItem toMediaItem(MusicTrack track) => MediaItem(
    id: track.id, title: track.title, artist: track.artist, album: track.album,
    artUri: track.artworkUrl == null ? null : Uri.tryParse(track.artworkUrl!),
    duration: track.duration,
    extras: {'url': track.streamUrl, 'localPath': track.localPath, 'license': track.licenseUrl ?? ''},
  );

  Future<void> playTracks(List<MusicTrack> tracks, {int startIndex = 0}) async {
    if (tracks.isEmpty) return;
    final items = tracks.map(toMediaItem).toList(growable: false);
    final safeIndex = startIndex.clamp(0, tracks.length - 1);
    queue.add(items);
    await _player.setAudioSources(
      tracks.map((track) => AudioSource.uri(track.isLocal ? Uri.file(track.localPath!) : Uri.parse(track.streamUrl))).toList(),
      initialIndex: safeIndex,
      preload: true,
    );
    mediaItem.add(items[safeIndex]);
    await _player.play();
  }

  @override Future<void> play() => _player.play();
  @override Future<void> pause() => _player.pause();
  @override Future<void> seek(Duration position) => _player.seek(position);
  @override Future<void> skipToNext() => _player.seekToNext();
  @override Future<void> skipToPrevious() => _player.seekToPrevious();
  @override Future<void> stop() async { await _player.stop(); await super.stop(); }

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Future<void> setSpeed(double speed) => _player.setSpeed(speed.clamp(0.5, 2.0));
  Future<void> setShuffle(bool enabled) => _player.setShuffleModeEnabled(enabled);
  Future<void> setRepeatAll() => _player.setLoopMode(LoopMode.all);
}
