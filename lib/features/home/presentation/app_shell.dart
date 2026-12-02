import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers.dart';
import '../../player/domain/music_track.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});
  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _tab = 0;
  final _search = TextEditingController();
  List<MusicTrack> _tracks = const [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFeatured();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadFeatured() async {
    setState(() { _loading = true; _error = null; });
    try {
      _tracks = await ref.read(musicRepositoryProvider).getFeaturedTracks();
      if (_tracks.isEmpty) _error = 'Add a Jamendo client ID to enable online music.';
    } catch (_) {
      _error = 'Could not load music. Check your connection and try again.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _searchTracks(String value) async {
    if (value.trim().isEmpty) return _loadFeatured();
    setState(() { _loading = true; _error = null; });
    try {
      _tracks = await ref.read(musicRepositoryProvider).searchTracks(value);
    } catch (_) {
      _error = 'Search failed. Please try again.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _play(MusicTrack track) async {
    final handler = ref.read(audioHandlerProvider);
    final list = _tracks.isEmpty ? [track] : _tracks;
    final index = list.indexOf(track);
    await handler.playTracks(list, startIndex: index < 0 ? 0 : index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(child: IndexedStack(index: _tab, children: [
            _home(),
            _searchPage(),
            _simplePage('Your Library', Icons.library_music_outlined, 'Your playlists and liked songs will appear here.'),
            _simplePage('Downloads', Icons.download_outlined, 'Downloaded tracks will appear here.'),
          ])),
          _miniPlayer(),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(icon: Icon(Icons.library_music_outlined), label: 'Library'),
          NavigationDestination(icon: Icon(Icons.download_outlined), label: 'Downloads'),
        ],
      ),
    );
  }

  Widget _home() => RefreshIndicator(
    onRefresh: _loadFeatured,
    child: ListView(padding: const EdgeInsets.fromLTRB(20, 22, 20, 20), children: [
      const Row(children: [
        Expanded(child: Text('Home', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800))),
        CircleAvatar(child: Icon(Icons.person)),
      ]),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: const Color(0xFF1B1D23), borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.music_note, color: Color(0xFFFF3155), size: 36),
            SizedBox(width: 14),
            Expanded(child: Text('Free music, online and offline', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
          ]),
          const SizedBox(height: 8),
          const Text('Discover independent artists and music shared under open licences.', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 12),
          FilledButton(onPressed: _loadFeatured, child: const Text('Explore free music')),
        ]),
      ),
      const SizedBox(height: 22),
      const Text('Top picks for you', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
      const SizedBox(height: 14),
      if (_loading) const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()))
      else if (_tracks.isEmpty) _emptyState(_error ?? 'No tracks found.')
      else SizedBox(
        height: 255,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _tracks.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (context, index) {
            final track = _tracks[index];
            return SizedBox(width: 205, child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _play(track),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: track.artworkUrl == null
                    ? Container(color: const Color(0xFF242833), child: const Center(child: Icon(Icons.album, size: 58)))
                    : CachedNetworkImage(imageUrl: track.artworkUrl!, fit: BoxFit.cover, width: 205,
                        placeholder: (_, __) => Container(color: const Color(0xFF242833)),
                        errorWidget: (_, __, ___) => Container(color: const Color(0xFF242833), child: const Icon(Icons.music_note))),
                )),
                const SizedBox(height: 8),
                Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12)),
              ]),
            ));
          },
        ),
      ),
    ]),
  );

  Widget _searchPage() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Search', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
      const SizedBox(height: 18),
      TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        onSubmitted: _searchTracks,
        decoration: InputDecoration(
          hintText: 'Songs, artists and albums',
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: const Color(0xFF20232A),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        ),
      ),
      const SizedBox(height: 14),
      Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) :
        _tracks.isEmpty ? _emptyState(_error ?? 'Search for free music.') :
        ListView.builder(itemCount: _tracks.length, itemBuilder: (_, i) {
          final track = _tracks[i];
          return ListTile(
            leading: track.artworkUrl == null ? const Icon(Icons.music_note) : ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedNetworkImage(imageUrl: track.artworkUrl!, width: 48, height: 48, fit: BoxFit.cover),
            ),
            title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(track.artist + ' · ' + (track.licenseUrl == null ? 'Licence details unavailable' : 'Open licence')),
            trailing: IconButton(icon: const Icon(Icons.play_arrow), onPressed: () => _play(track)),
          );
        })),
    ]),
  );

  Widget _simplePage(String title, IconData icon, String message) => Center(
    child: Padding(padding: const EdgeInsets.all(30), child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 58, color: Colors.white54),
        const SizedBox(height: 14),
        Text(title, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)),
      ],
    )),
  );

  Widget _emptyState(String message) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Center(child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60))),
  );

  Widget _miniPlayer() {
    final handler = ref.watch(audioHandlerProvider);
    return StreamBuilder<MediaItem?>(
      stream: handler.mediaItem,
      builder: (context, snapshot) {
        final item = snapshot.data;
        if (item == null) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.fromLTRB(10, 4, 10, 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: const Color(0xFF242630), borderRadius: BorderRadius.circular(15)),
          child: Row(children: [
            const Icon(Icons.graphic_eq, color: Color(0xFFFF3155)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(item.artist ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ])),
            StreamBuilder<PlaybackState>(
              stream: handler.playbackState,
              builder: (_, state) {
                final playing = state.data?.playing ?? false;
                return IconButton(icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  onPressed: () => playing ? handler.pause() : handler.play());
              },
            ),
            IconButton(icon: const Icon(Icons.skip_next), onPressed: handler.skipToNext),
          ]),
        );
      },
    );
  }
}
