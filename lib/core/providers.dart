import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../main.dart';
import '../features/music/data/jamendo_repository.dart';
import '../features/music/domain/music_repository.dart';
import '../features/player/data/wave_audio_handler.dart';

final dioProvider = Provider<Dio>((ref) => Dio(BaseOptions(
  connectTimeout: const Duration(seconds: 12),
  receiveTimeout: const Duration(seconds: 20),
  headers: {'User-Agent': 'BlueTune/2.0'},
)));

final musicRepositoryProvider = Provider<MusicRepository>((ref) {
  const clientId = String.fromEnvironment('JAMENDO_CLIENT_ID');
  return JamendoRepository(ref.watch(dioProvider), clientId);
});

final audioHandlerProvider = Provider<WaveAudioHandler>((ref) {
  return waveAudioHandler as WaveAudioHandler;
});
