class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.streamUrl,
    this.album = '',
    this.artworkUrl,
    this.licenseUrl,
    this.duration = Duration.zero,
    this.localPath,
  });

  final String id;
  final String title;
  final String artist;
  final String streamUrl;
  final String album;
  final String? artworkUrl;
  final String? licenseUrl;
  final Duration duration;
  final String? localPath;

  bool get isLocal => localPath != null;

  factory MusicTrack.fromJamendo(Map<String, dynamic> json) {
    final seconds = int.tryParse('${json['duration'] ?? 0}') ?? 0;
    return MusicTrack(
      id: '${json['id']}',
      title: '${json['name'] ?? 'Unknown track'}',
      artist: '${json['artist_name'] ?? 'Unknown artist'}',
      album: '${json['album_name'] ?? ''}',
      streamUrl: '${json['audio'] ?? ''}',
      artworkUrl: json['image'] as String?,
      licenseUrl: json['license_ccurl'] as String?,
      duration: Duration(seconds: seconds),
    );
  }
}
