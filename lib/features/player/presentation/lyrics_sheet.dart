import 'package:flutter/material.dart';
import '../domain/lrc_lyrics.dart';
import '../domain/music_track.dart';
import '../data/wave_audio_handler.dart';

class LyricsSheet extends StatefulWidget {
  const LyricsSheet({super.key, required this.track, required this.handler, required this.lrc});
  final MusicTrack track;
  final WaveAudioHandler handler;
  final String lrc;

  @override
  State<LyricsSheet> createState() => _LyricsSheetState();
}

class _LyricsSheetState extends State<LyricsSheet> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lines = LrcLyrics.parse(widget.lrc);
    return Container(
      height: MediaQuery.sizeOf(context).height * .78,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A3154), Color(0xFF080D18)],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(9))),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                const Text('SYNCED LYRICS', style: TextStyle(color: Color(0xFF8ABEFF), letterSpacing: 2, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 7),
                Text(widget.track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                Text(widget.track.artist, style: const TextStyle(color: Colors.white60)),
              ]),
            ),
            Expanded(
              child: lines.isEmpty
                  ? const Center(child: Padding(padding: EdgeInsets.all(28), child: Text('No timed lyrics yet. Import an .lrc file for this song.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70))))
                  : StreamBuilder<Duration>(
                      stream: widget.handler.positionStream,
                      initialData: Duration.zero,
                      builder: (context, snapshot) {
                        final active = LrcLyrics.activeIndex(lines, snapshot.data ?? Duration.zero);
                        return ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                          itemCount: lines.length,
                          itemBuilder: (context, index) {
                            final selected = index == active;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
                              margin: const EdgeInsets.symmetric(vertical: 3),
                              decoration: BoxDecoration(
                                color: selected ? Colors.white.withOpacity(.10) : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                lines[index].text,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: selected ? Colors.white : Colors.white.withOpacity(.43),
                                  fontSize: selected ? 22 : 17,
                                  height: 1.35,
                                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
