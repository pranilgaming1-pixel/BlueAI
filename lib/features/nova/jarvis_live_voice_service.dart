import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:gemini_live/gemini_live.dart';
import 'package:record/record.dart';

/// Realtime Gemini Live transport for J.A.R.V.I.S.
/// The API key is entered by the owner in-app and stored using Android Keystore-backed
/// encrypted storage. For a public release, replace this with server-minted ephemeral tokens.
class JarvisLiveVoiceService {
  static const _phone = MethodChannel('nova/phone_control');
  static const _keyName = 'jarvis_gemini_api_key';
  static const _storage = FlutterSecureStorage();

  final AudioRecorder _recorder = AudioRecorder();
  GoogleGenAI? _client;
  LiveSession? _session;
  StreamSubscription<Uint8List>? _micSubscription;
  AudioSource? _speaker;
  bool _soloudReady = false;
  bool _starting = false;

  bool get isConnected => _session != null && !_session!.isClosed;

  Future<bool> hasApiKey() async =>
      (await _storage.read(key: _keyName))?.trim().isNotEmpty ?? false;

  Future<void> saveApiKey(String value) async {
    final key = value.trim();
    if (key.isEmpty) {
      await _storage.delete(key: _keyName);
    } else {
      await _storage.write(key: _keyName, value: key);
    }
  }

  Future<void> connect({
    required void Function(String text) onText,
    required void Function(String status) onStatus,
    required void Function(String error) onError,
  }) async {
    if (_starting || isConnected) return;
    _starting = true;
    try {
      final apiKey = (await _storage.read(key: _keyName))?.trim() ?? '';
      if (apiKey.isEmpty) {
        throw StateError('Add your Gemini API key in JARVIS settings first.');
      }
      if (!await _recorder.hasPermission()) {
        throw StateError('Microphone permission is required for Live voice.');
      }

      onStatus('Connecting to Gemini Live…');
      _client = GoogleGenAI(apiKey: apiKey);
      _session = await _client!.live.connect(
        LiveConnectParameters(
          model: 'gemini-3.8-live',
          config: LiveConnectConfig(
            responseModalities: [Modality.AUDIO],
            speechConfig: SpeechConfig.fromLiveVoice(GeminiLiveVoice.puck),
            systemInstruction: 'You are J.A.R.V.I.S. (Just A Rather Very Intelligent System), a calm, capable, concise personal voice assistant. Speak naturally in clear British English. Address the user politely as Sir when natural. Be honest about uncertainty. Never claim to have performed a phone action unless the app confirms it. You may use the provided phone tools only for the explicitly requested actions. Ask for confirmation before actions that send messages, place calls, share information, or change important device settings.',
          ),
          tools: [
            Tool(functionDeclarations: [
              FunctionDeclaration(
                name: 'open_phone_app',
                description: 'Open one of the supported apps on the user phone when explicitly asked.',
                parameters: {
                  'type': 'OBJECT',
                  'properties': {
                    'app': {'type': 'STRING', 'enum': ['camera', 'youtube', 'maps', 'gmail', 'messages', 'phone', 'browser', 'settings']},
                  },
                  'required': ['app'],
                },
              ),
              FunctionDeclaration(
                name: 'get_battery_level',
                description: 'Read the current phone battery percentage.',
                parameters: {'type': 'OBJECT', 'properties': {}},
              ),
              FunctionDeclaration(
                name: 'get_local_time',
                description: 'Get the current local time on the phone.',
                parameters: {'type': 'OBJECT', 'properties': {}},
              ),
            ]),
          ],
          callbacks: LiveCallbacks(
            onOpen: () => onStatus('Connected • Listening'),
            onMessage: (message) {
              final text = message.text;
              if (text != null && text.trim().isNotEmpty) onText(text.trim());
              final audio = message.data;
              if (audio != null && audio.isNotEmpty) _playPcm(base64Decode(audio));
              if (message.serverContent?.interrupted ?? false) _flushSpeaker();
              if (message.serverContent?.turnComplete ?? false) onStatus('Live • Listening');
              final calls = message.toolCall?.functionCalls ?? const <FunctionCall>[];
              for (final call in calls) {
                unawaited(_handleTool(call, onStatus, onError));
              }
            },
            onError: (error, stack) => onError(error.toString()),
            onClose: (code, reason) => onStatus('Live session disconnected'),
          ),
        ),
      );

      await SoLoud.instance.init();
      _soloudReady = true;
      _speaker = SoLoud.instance.setBufferStream(
        sampleRate: 24000,
        channels: Channels.mono,
        format: BufferType.s16le,
        bufferingType: BufferingType.released,
      );
      final mic = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
        ),
      );
      _micSubscription = mic.listen(
        (chunk) => _session?.sendAudio(chunk),
        onError: (Object error) => onError('Microphone stream error: $error'),
      );
      onStatus('Live • Speak naturally');
    } catch (error) {
      await disconnect();
      onError(error.toString().replaceFirst('Bad state: ', ''));
      rethrow;
    } finally {
      _starting = false;
    }
  }

  Future<void> _handleTool(
    FunctionCall call,
    void Function(String) onStatus,
    void Function(String) onError,
  ) async {
    final id = call.id;
    final name = call.name;
    if (id == null || name == null || _session == null) return;
    try {
      final args = call.args ?? <String, dynamic>{};
      Map<String, dynamic> response;
      if (name == 'get_battery_level') {
        final level = await _phone.invokeMethod<int>('getBatteryLevel');
        response = {'success': level != null, 'batteryPercent': level};
      } else if (name == 'get_local_time') {
        response = {'success': true, 'localTime': DateTime.now().toLocal().toString()};
      } else if (name == 'open_phone_app') {
        final app = args['app'] as String? ?? '';
        const packages = {
          'youtube': 'com.google.android.youtube',
          'maps': 'com.google.android.apps.maps',
          'gmail': 'com.google.android.gm',
        };
        if (packages.containsKey(app)) {
          await _phone.invokeMethod('openApp', {'packageName': packages[app]});
        } else {
          await _phone.invokeMethod('openSystemFeature', {'feature': app});
        }
        response = {'success': true, 'opened': app};
      } else {
        response = {'success': false, 'message': 'Unsupported phone action'};
      }
      _session?.sendFunctionResponse(id: id, name: name, response: response);
      onStatus('Live • Speak naturally');
    } catch (error) {
      onError('Phone action failed: $error');
      _session?.sendFunctionResponse(id: id, name: name, response: {'success': false, 'message': 'The phone could not complete that action.'});
    }
  }

  void sendText(String text) {
    if (isConnected && text.trim().isNotEmpty) _session!.sendText(text.trim());
  }

  void _playPcm(Uint8List pcm) {
    if (!_soloudReady) return;
    _speaker ??= SoLoud.instance.setBufferStream(
      sampleRate: 24000,
      channels: Channels.mono,
      format: BufferType.s16le,
      bufferingType: BufferingType.released,
    );
    final source = _speaker!;
    if (SoLoud.instance.getActiveVoiceCount() == 0) {
      SoLoud.instance.play(source);
    }
    SoLoud.instance.addAudioDataStream(source, pcm);
  }

  void _flushSpeaker() {
    final source = _speaker;
    if (source != null && _soloudReady) {
      unawaited(SoLoud.instance.disposeSource(source));
      _speaker = null;
    }
  }

  Future<void> disconnect() async {
    await _micSubscription?.cancel();
    _micSubscription = null;
    try { await _recorder.stop(); } catch (_) {}
    _flushSpeaker();
    try { await _session?.close(); } catch (_) {}
    _session = null;
    _client?.close();
    _client = null;
  }

  Future<void> dispose() async {
    await disconnect();
    await _recorder.dispose();
    if (_soloudReady) {
      try { await SoLoud.instance.deinit(); } catch (_) {}
      _soloudReady = false;
    }
  }
}
