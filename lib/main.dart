import 'package:audio_service/audio_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'features/player/data/wave_audio_handler.dart';

late final AudioHandler waveAudioHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  waveAudioHandler = await AudioService.init(
    builder: WaveAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.bluetune.playback',
      androidNotificationChannelName: 'BlueTune playback',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );
  runApp(const ProviderScope(child: BlueTuneApp()));
}
