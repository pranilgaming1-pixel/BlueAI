class LyricLine {
  const LyricLine(this.time, this.text);
  final Duration time;
  final String text;
}

class LrcLyrics {
  static final _stamp = RegExp(r'\\[(\\d{1,2}):(\\d{2})(?:[.:](\\d{1,3}))?\\]');

  static List<LyricLine> parse(String source) {
    final lines = <LyricLine>[];
    for (final raw in source.split(RegExp(r'\\r?\\n'))) {
      final matches = _stamp.allMatches(raw).toList();
      if (matches.isEmpty) continue;
      final text = raw.replaceAll(_stamp, '').trim();
      if (text.isEmpty) continue;
      for (final match in matches) {
        final minutes = int.parse(match.group(1)!);
        final seconds = int.parse(match.group(2)!);
        final fraction = match.group(3) ?? '0';
        final millis = fraction.length == 1
            ? int.parse(fraction) * 100
            : fraction.length == 2
                ? int.parse(fraction) * 10
                : int.parse(fraction);
        lines.add(LyricLine(
          Duration(minutes: minutes, seconds: seconds, milliseconds: millis),
          text,
        ));
      }
    }
    lines.sort((a, b) => a.time.compareTo(b.time));
    return List.unmodifiable(lines);
  }

  static int activeIndex(List<LyricLine> lines, Duration position) {
    var low = 0;
    var high = lines.length - 1;
    var answer = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (lines[mid].time <= position) {
        answer = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return answer;
  }
}
