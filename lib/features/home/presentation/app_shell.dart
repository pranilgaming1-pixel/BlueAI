import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:whisper_kit/whisper_kit.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../player/domain/music_track.dart';
import '../../player/presentation/lyrics_sheet.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});
  @override ConsumerState<AppShell> createState() => _AppShellState();
}
class _AppShellState extends ConsumerState<AppShell> {
  int _tab = 0;
  final _search = TextEditingController();
  List<MusicTrack> _tracks = [];
  List<MusicTrack> _local = [];
  bool _loading = false;
  bool _generatingLyrics = false;
  String? _error;
  final Map<String, String> _lyrics = {};

  @override
  void initState() { super.initState(); _restoreLocal(); _load(); }
  @override
  void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _restoreLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final paths = prefs.getStringList('bluetune.local.paths') ?? [];
    final restored = <MusicTrack>[];
    for (final path in paths) {
      if (!File(path).existsSync()) continue;
      restored.add(_trackFromPath(path));
    }
    if (mounted) setState(() => _local = restored);
  }


  MusicTrack _trackFromPath(String path) {
    final file = File(path);
    final fallback = path.split(Platform.pathSeparator).last
        .replaceFirst(RegExp(r'^\d+_'), '')
        .replaceAll(RegExp(r'\.[^.]+$'), '');
    try {
      final metadata = readMetadata(file, getImage: false);
      final title = metadata.title?.trim();
      final artist = metadata.artist?.trim();
      return MusicTrack(
        id: 'local:$path',
        title: title == null || title.isEmpty ? fallback : title,
        artist: artist == null || artist.isEmpty ? 'Unknown artist' : artist,
        streamUrl: '',
        localPath: path,
      );
    } catch (_) {
      return MusicTrack(
        id: 'local:$path',
        title: fallback,
        artist: 'Unknown artist',
        streamUrl: '',
        localPath: path,
      );
    }
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try { _tracks = await ref.read(musicRepositoryProvider).getFeaturedTracks(); if (_tracks.isEmpty) _error = 'Online catalogue unavailable. Configure a Jamendo client ID.'; }
    catch (_) { _error = 'Could not load online music.'; }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _searchFor(String query) async {
    if (query.trim().isEmpty) return _load();
    setState(() { _loading = true; _error = null; });
    try { _tracks = await ref.read(musicRepositoryProvider).searchTracks(query); }
    catch (_) { _error = 'Search failed.'; }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _pick() async {
    try {
      // Ask for Android's music/audio permission before opening the device picker.
      if (Platform.isAndroid) {
        var permission = await Permission.audio.request();
        if (!permission.isGranted) {
          permission = await Permission.storage.request();
        }
        if (!permission.isGranted) {
          _toast('Please allow BlueTune to access audio files in Settings, then try again.');
          return;
        }
      }
      final result = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: true);
      if (result == null) return;
      final docs = await getApplicationDocumentsDirectory();
      final musicDir = Directory(docs.path + '/BlueTuneMusic');
      await musicDir.create(recursive: true);
      final added = <MusicTrack>[];
      for (final picked in result.files) {
        final source = picked.path;
        if (source == null || !File(source).existsSync()) continue;
        final safeName = picked.name.replaceAll(RegExp(r'[^a-zA-Z0-9._ -]'), '_');
        final destination = musicDir.path + '/' + DateTime.now().microsecondsSinceEpoch.toString() + '_' + safeName;
        final saved = await File(source).copy(destination);
        added.add(MusicTrack(id: 'local:${saved.path}', title: picked.name.replaceAll(RegExp(r'\.[^.]+$'), ''), artist: 'On this device', streamUrl: '', localPath: saved.path));
      }
      if (added.isEmpty) { _toast('No accessible audio files selected.'); return; }
      setState(() { _local = [..._local, ...added]; _tab = 2; });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('bluetune.local.paths', _local.map((track) => track.localPath!).toList());
      _toast('${added.length} song(s) added to My music.');
    } catch (_) { _toast('Could not import device audio.'); }
  }

  void _toast(String message) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message))); }

  Future<void> _play(MusicTrack track, List<MusicTrack> list) async {
    try { final index = list.indexOf(track); await ref.read(audioHandlerProvider).playTracks(list, startIndex: index < 0 ? 0 : index); }
    catch (_) { _toast('This audio file could not be played.'); }
  }

  Future<void> _generateLyrics(MusicTrack track) async {
    final sourcePath = track.localPath;
    if (sourcePath == null || !File(sourcePath).existsSync()) {
      _toast('Offline AI lyrics currently works with songs imported from your device.');
      return;
    }
    if (_generatingLyrics) return;
    setState(() { _generatingLyrics = true; });
    File? wav;
    try {
      _toast('Preparing audio for offline AI…');
      final support = await getApplicationSupportDirectory();
      final work = Directory('${support.path}/BlueTuneAI');
      await work.create(recursive: true);
      final safeId = track.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      wav = File('${work.path}/${safeId}_lyrics.wav');
      final inputArg = sourcePath.replaceAll('"', r'\"');
      final outputArg = wav.path.replaceAll('"', r'\"');
      final conversion = await FFmpegKit.execute(
        '-y -i "$inputArg" -vn -ac 1 -ar 16000 -c:a pcm_s16le "$outputArg"',
      );
      final conversionCode = await conversion.getReturnCode();
      if ((conversionCode == null || conversionCode.getValue() != 0) || !await wav.exists()) {
        throw Exception('Could not decode this song for transcription.');
      }

      final modelDir = Directory('${support.path}/BlueTuneAI/models');
      await modelDir.create(recursive: true);
      final whisper = Whisper(
        model: WhisperModel.tiny,
        modelDir: modelDir.path,
      );
      _toast('Offline AI is preparing its small on-device model. First setup needs internet once.');
      final result = await whisper.transcribe(
        transcribeRequest: TranscribeRequest(
          audio: wav.path,
          language: 'auto',
          isNoTimestamps: false,
          splitOnWord: false,
          threads: 3,
        ),
      );
      final segments = result.segments ?? [];
      String lrc;
      if (segments.isNotEmpty) {
        lrc = segments
            .where((segment) => segment.text.trim().isNotEmpty)
            .map((segment) {
              final ms = segment.fromTs.inMilliseconds;
              final minutes = (ms ~/ 60000).toString().padLeft(2, '0');
              final seconds = ((ms % 60000) ~/ 1000).toString().padLeft(2, '0');
              final centiseconds = ((ms % 1000) ~/ 10).toString().padLeft(2, '0');
              return '[$minutes:$seconds.$centiseconds]${segment.text.trim()}';
            }).join('\n');
      } else {
        lrc = '[00:00.00]${result.text.trim()}';
      }
      if (lrc.trim().isEmpty || lrc == '[00:00.00]') {
        throw Exception('The AI could not detect clear vocals in this song.');
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('lyrics.' + track.id, lrc);
      if (!mounted) return;
      setState(() => _lyrics[track.id] = lrc);
      _toast('AI lyrics generated on this device. Check and correct any mistakes.');
      await _showLyrics(track);
    } catch (error) {
      _toast('Could not generate lyrics: ${error.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (wav != null && await wav.exists()) {
        try { await wav.delete(); } catch (_) {}
      }
      if (mounted) setState(() { _generatingLyrics = false; });
    }
  }

  Future<void> _importLyrics(MusicTrack track) async {
    try {
      final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['lrc'], withData: true);
      if (picked == null || picked.files.isEmpty) return;
      final bytes = picked.files.first.bytes;
      if (bytes == null) { _toast('Could not read this LRC file.'); return; }
      final lrc = String.fromCharCodes(bytes);
      if (lrc.trim().isEmpty) { _toast('The lyrics file is empty.'); return; }
      setState(() => _lyrics[track.id] = lrc);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('lyrics.' + track.id, lrc);
      _showLyrics(track);
    } catch (_) { _toast('Could not import lyrics.'); }
  }

  Future<void> _showLyrics(MusicTrack track) async {
    final prefs = await SharedPreferences.getInstance();
    final lrc = _lyrics[track.id] ?? prefs.getString('lyrics.' + track.id) ?? '';
    if (!mounted) return;
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 520),
        reverseDuration: Duration(milliseconds: 360),
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      ),
      builder: (_) => LyricsSheet(track: track, handler: ref.read(audioHandlerProvider), lrc: lrc));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    body: SafeArea(child: Column(children: [
      Expanded(child: IndexedStack(index: _tab, children: [_home(), _searchPage(), _device(), _downloads()])),
      _mini(),
    ])),
    bottomNavigationBar: SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      child: GlassSurface(
        padding: EdgeInsets.zero,
        radius: 22,
        child: NavigationBar(
          backgroundColor: Colors.transparent,
          indicatorColor: const Color(0xFF244879),
          selectedIndex: _tab, onDestinationSelected: (v) => setState(() => _tab = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
            NavigationDestination(icon: Icon(Icons.phone_android), label: 'My music'),
            NavigationDestination(icon: Icon(Icons.download), label: 'Downloads'),
          ],
        ),
      ),
    )),
  );

  Widget _head(String title, String subtitle) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface)),
      Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
    ]),
  );

  Widget _home() => RefreshIndicator(onRefresh: _load, child: ListView(physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()), children: [
    _head('BlueTune', 'Your music. Your way.'),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF1761C5), Color(0xFF12213D)]), borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('YOUR MUSIC, ALL IN ONE PLACE', style: TextStyle(color: Colors.white70, letterSpacing: 1.3, fontSize: 11)),
        const SizedBox(height: 10),
        const Text('Listen without limits.', style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.bold)),
        const SizedBox(height: 15),
        FilledButton.icon(onPressed: _pick, icon: const Icon(Icons.folder_open), label: const Text('Choose music on phone')),
      ]),
    )),
    Padding(padding: const EdgeInsets.fromLTRB(20, 24, 20, 10), child: Row(children: [
      Expanded(child: Text('Discover online', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 21, fontWeight: FontWeight.bold))),
      IconButton(onPressed: _load, icon: const Icon(Icons.refresh, color: Colors.white)),
    ])),
    if (_loading) const Center(child: CircularProgressIndicator())
    else if (_tracks.isEmpty) _empty(_error ?? 'No online tracks')
    else ..._tracks.map((t) => _tile(t, _tracks)),
  ]));

  Widget _searchPage() => Column(children: [
    _head('Search', 'Find music in the online catalogue'),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: TextField(
      controller: _search, onSubmitted: _searchFor, style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(hintText: 'Song or artist', prefixIcon: const Icon(Icons.search), filled: true, fillColor: const Color(0xFF172238),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none)),
    )),
    Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) : _tracks.isEmpty ? _empty(_error ?? 'Search above') : ListView(physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()), children: _tracks.map((t) => _tile(t, _tracks)).toList())),
  ]);

  Widget _device() => Column(children: [
    _head('My music', 'Audio saved on your phone'),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: SizedBox(width: double.infinity,
      child: FilledButton.icon(onPressed: _pick, icon: const Icon(Icons.add), label: const Text('Browse device audio')))),
    Expanded(child: _local.isEmpty ? _empty('Browse your phone and select songs to play them here.') : ListView(physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()), children: _local.map((t) => _tile(t, _local)).toList())),
  ]);

  Widget _downloads() => Column(children: [_head('Downloads', 'Offline listening'), Expanded(child: _empty('Imported device tracks are available in My music.'))]);

  Widget _tile(MusicTrack t, List<MusicTrack> src) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    child: GlassSurface(radius: 18, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      onTap: () => _play(t, src),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: Container(width: 48, height: 48, decoration: BoxDecoration(color: const Color(0xFF1D3152), borderRadius: BorderRadius.circular(12)),
          child: t.artworkUrl == null ? const Icon(Icons.music_note, color: Color(0xFF83B6FF)) : ClipRRect(borderRadius: BorderRadius.circular(12),
            child: CachedNetworkImage(imageUrl: t.artworkUrl!, fit: BoxFit.cover, errorWidget: (_, __, ___) => const Icon(Icons.music_note)))),
        title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600)),
        subtitle: Text(t.artist, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(tooltip: 'Generate lyrics with offline AI', onPressed: _generatingLyrics ? null : () => _generateLyrics(t), icon: const Icon(Icons.auto_awesome, color: Color(0xFF9CCAFF))),
          IconButton(tooltip: 'Import synced LRC lyrics', onPressed: () => _importLyrics(t), icon: const Icon(Icons.lyrics_outlined, color: Color(0xFF9CCAFF))),
          IconButton(onPressed: () => _play(t, src), icon: const Icon(Icons.play_circle_fill, color: Color(0xFF69A7FF), size: 32)),
        ]),
      ),
    ),
  );

  Widget _empty(String message) => Center(child: Padding(padding: const EdgeInsets.all(28),
    child: Text(message, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))));


  Future<PaletteGenerator?> _paletteFor(MediaItem item) async {
    final uri = item.artUri;
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return null;
    try {
      return await PaletteGenerator.fromImageProvider(
        CachedNetworkImageProvider(uri.toString()),
        maximumColorCount: 16,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _showNowPlaying() async {
    final handler = ref.read(audioHandlerProvider);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: AnimationStyle(
        duration: const Duration(milliseconds: 520),
        reverseDuration: const Duration(milliseconds: 360),
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: StreamBuilder<MediaItem?>(
            stream: handler.mediaItem,
            builder: (context, snapshot) {
              final item = snapshot.data;
              if (item == null) return const SizedBox.shrink();
              return FutureBuilder<PaletteGenerator?>(
                future: _paletteFor(item),
                builder: (context, paletteSnapshot) {
                  final artworkTint = paletteSnapshot.data?.dominantColor?.color;
                  return GlassSurface(
                    radius: 30,
                    blurSigma: 26,
                    tint: artworkTint ?? Theme.of(context).colorScheme.surface,
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                    child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(.30),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Container(
                      width: 210,
                      height: 210,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF64B5FF), Color(0xFF164A91), Color(0xFF101C32)],
                        ),
                        boxShadow: [
                          BoxShadow(color: const Color(0xFF3987F5).withOpacity(.28), blurRadius: 34, spreadRadius: 2),
                        ],
                      ),
                      child: item.artUri != null &&
                              (item.artUri!.scheme == 'https' || item.artUri!.scheme == 'http')
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(28),
                              child: CachedNetworkImage(
                                imageUrl: item.artUri.toString(),
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) => const Icon(Icons.graphic_eq_rounded, size: 92, color: Colors.white),
                              ),
                            )
                          : const Icon(Icons.graphic_eq_rounded, size: 92, color: Colors.white),
                    ),
                    const SizedBox(height: 26),
                    Text(item.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface)),
                    const SizedBox(height: 6),
                    Text(item.artist ?? 'Unknown artist',
                      style: TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 22),
                    StreamBuilder<PlaybackState>(
                      stream: handler.playbackState,
                      builder: (context, state) {
                        final playing = state.data?.playing ?? false;
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              iconSize: 34,
                              onPressed: handler.skipToPrevious,
                              icon: const Icon(Icons.skip_previous_rounded),
                            ),
                            const SizedBox(width: 18),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                shape: const CircleBorder(),
                                padding: const EdgeInsets.all(18),
                                backgroundColor: const Color(0xFF347FE4),
                              ),
                              onPressed: () => playing ? handler.pause() : handler.play(),
                              child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 34),
                            ),
                            const SizedBox(width: 18),
                            IconButton(
                              iconSize: 34,
                              onPressed: handler.skipToNext,
                              icon: const Icon(Icons.skip_next_rounded),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _mini() {
    final h = ref.watch(audioHandlerProvider);
    return StreamBuilder<MediaItem?>(stream: h.mediaItem, builder: (context, snapshot) {
      final m = snapshot.data;
      if (m == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: GlassSurface(radius: 18, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Row(children: [
          const Icon(Icons.equalizer, color: Color(0xFF80B7FF)), const SizedBox(width: 10),
          Expanded(child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _showNowPlaying,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600)),
              Text(m.artist ?? '', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
            ]),
          )),
          StreamBuilder<PlaybackState>(stream: h.playbackState, builder: (_, p) {
            final playing = p.data?.playing ?? false;
            return IconButton(onPressed: () => playing ? h.pause() : h.play(), icon: Icon(playing ? Icons.pause : Icons.play_arrow, color: Theme.of(context).colorScheme.onSurface));
          }),
          IconButton(onPressed: h.skipToNext, icon: Icon(Icons.skip_next, color: Theme.of(context).colorScheme.onSurface)),
          ]),
        ),
      );
    });
  }
}
