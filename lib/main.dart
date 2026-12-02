import 'package:audio_service/audio_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'features/player/data/wave_audio_handler.dart';

late final AudioHandler waveAudioHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Never block the app's first screen on Android media-service startup.
  try {
    waveAudioHandler = await AudioService.init(
      builder: WaveAudioHandler.new,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.bluetune.playback',
        androidNotificationChannelName: 'BlueTune playback',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (error, stackTrace) {
    FlutterError.reportError(FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'BlueTune audio startup',
      context: ErrorDescription('while starting the background audio service'),
    ));
    // Keep the app usable even if the optional background service cannot start.
    waveAudioHandler = WaveAudioHandler();
  }

  runApp(const ProviderScope(child: BlueTuneApp()));
}
