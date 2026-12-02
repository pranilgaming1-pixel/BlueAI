import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/widgets/glass_surface.dart';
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
  late String _lrc;
  int _lastActive = -2;
  final List<GlobalKey> _lineKeys = [];

  @override
  void initState() { super.initState(); _lrc = widget.lrc; }

  Future<void> _editLyrics() async {
    final controller = TextEditingController(text: _lrc);
    final edited = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22),
        child: GlassSurface(
          radius: 26,
          blurSigma: 24,
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Edit synced lyrics', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                maxLines: 12,
                minLines: 6,
                decoration: const InputDecoration(
                  hintText: '[00:12.34] lyric text',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text), child: const Text('Save')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    controller.dispose();
    if (edited != null && mounted) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('lyrics.' + widget.track.id, edited);
      setState(() { _lrc = edited; _lastActive = -2; });
    }
  }
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lines = LrcLyrics.parse(_lrc);
    while (_lineKeys.length < lines.length) { _lineKeys.add(GlobalKey()); }
    if (_lineKeys.length > lines.length) { _lineKeys.removeRange(lines.length, _lineKeys.length); }
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
      height: MediaQuery.sizeOf(context).height * .78,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xEE1A3154), Color(0xF2080D18)],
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
                Align(alignment: Alignment.centerRight, child: IconButton(tooltip: 'Edit lyrics and timestamps', onPressed: _editLyrics, icon: const Icon(Icons.edit_rounded, color: Color(0xFF9CCAFF)))),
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
                        if (active >= 0 && active != _lastActive) {
                          _lastActive = active;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && active < _lineKeys.length && _lineKeys[active].currentContext != null) {
                              Scrollable.ensureVisible(_lineKeys[active].currentContext!, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic, alignment: .5);
                            }
                          });
                        }
                        return ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                          itemCount: lines.length,
                          itemBuilder: (context, index) {
                            final selected = index == active;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
                              margin: const EdgeInsets.symmetric(vertical: 3),
                              decoration: BoxDecoration(
                                color: selected ? Colors.white.withOpacity(.10) : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              key: _lineKeys[index],
                              child: Text(
                                lines[index].text,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: selected ? Colors.white : Colors.white.withOpacity(.43),
                                  fontSize: selected ? 23 : 16,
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
        ),
      ),
    );
  }
}
