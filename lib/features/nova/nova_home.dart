import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import 'jarvis_live_voice_service.dart';
import '../phone_control/phone_control_bridge.dart';

class NovaHome extends StatefulWidget {
  const NovaHome({super.key});
  @override State<NovaHome> createState() => _NovaHomeState();
}

class _NovaHomeState extends State<NovaHome> with TickerProviderStateMixin {
  static const _channel = MethodChannel('nova/phone_control');
  static const _blue = Color(0xFF66B8FF);
  static const _cyan = Color(0xFF43E0FF);
  final _bridge = PhoneControlBridge();
  final _input = TextEditingController();
  final _speech = stt.SpeechToText();
  final _tts = FlutterTts();
  final _liveVoice = JarvisLiveVoiceService();
  bool _apiConfigured = false;
  bool _connecting = false;
  late final AnimationController _orb = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..repeat(reverse: true);
  late final AnimationController _rings = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat();
  String _reply = 'I’m here. What would you like to do?';
  String _heard = '';
  String _status = 'Ready when you are';
  String _screen = '';
  bool _listening = false, _speaking = false, _busy = false, _liveMode = false, _accessibility = false;
  bool get _active => _listening || _speaking || _busy;

  @override void initState() { super.initState(); _setup(); }
  Future<void> _setup() async {
    await _tts.setLanguage('en-GB');
    await _tts.setSpeechRate(0.46);
    await _tts.setPitch(1.0);
    _tts.setStartHandler(() { if (mounted) setState(() { _speaking = true; _listening = false; _status = 'Speaking'; }); });
    _tts.setCompletionHandler(() {
      if (!mounted) return;
      setState(() { _speaking = false; _status = _liveMode ? 'Listening for you' : 'Ready when you are'; });
      if (_liveMode) _restartListening();
    });
    _tts.setCancelHandler(() { if (mounted) setState(() => _speaking = false); });
    _tts.setErrorHandler((_) { if (mounted) setState(() => _speaking = false); });
    await _refreshPermission();
    _apiConfigured = await _liveVoice.hasApiKey();
    if (mounted) setState(() {});
  }
  Future<void> _refreshPermission() async {
    try { final enabled = await _bridge.isAccessibilityEnabled(); if (mounted) setState(() => _accessibility = enabled); } catch (_) {}
  }
  @override void dispose() { _orb.dispose(); _rings.dispose(); _input.dispose(); _speech.stop(); _tts.stop(); _liveVoice.dispose(); super.dispose(); }

  Future<void> _toggleLive() async {
    if (_liveMode) { await _endLive(); return; }
    if (!_apiConfigured) { await _showApiKeySettings(); if (!_apiConfigured) return; }
    setState(() { _liveMode = true; _connecting = true; _heard = ''; _status = 'Connecting to Gemini Live…'; });
    await _tts.stop();
    try {
      await _liveVoice.connect(
        onText: (text) { if (mounted) setState(() { _reply = text; _speaking = true; _listening = false; _status = 'JARVIS is responding'; }); },
        onStatus: (status) { if (mounted) setState(() { _status = status; _connecting = false; _speaking = status.contains('responding') ? _speaking : false; _listening = status.contains('Listening') || status.contains('Speak naturally'); }); },
        onError: (error) { if (mounted) setState(() { _status = error; _reply = error; _connecting = false; }); },
      );
    } catch (error) {
      if (mounted) setState(() { _liveMode = false; _connecting = false; _status = error.toString().replaceFirst('Bad state: ', ''); });
    }
  }
  Future<void> _endLive() async {
    await _liveVoice.disconnect();
    if (mounted) setState(() { _liveMode = false; _listening = false; _speaking = false; _connecting = false; _status = 'Live conversation ended'; });
    await _speech.stop();
    await _tts.stop();
  }

  Future<void> _showApiKeySettings() async {
    final controller = TextEditingController();
    final existing = await const FlutterSecureStorage().read(key: 'jarvis_gemini_api_key');
    controller.text = existing ?? '';
    if (!mounted) { controller.dispose(); return; }
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF10233A),
      title: const Text('Gemini Live connection', style: TextStyle(color: Colors.white)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Add your Gemini API key to enable real-time AI voice conversations. It is stored in encrypted device storage and is never committed to your GitHub repository.', style: TextStyle(color: Color(0xFFB8CDE4), height: 1.4)),
        const SizedBox(height: 14),
        TextField(controller: controller, obscureText: true, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Gemini API key', labelStyle: TextStyle(color: Color(0xFF9AB9DB)), enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF4776A6))), focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF66B8FF))))),
        Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => launchUrl(Uri.parse('https://aistudio.google.com/app/apikey'), mode: LaunchMode.externalApplication), child: const Text('Google AI Studio', style: TextStyle(color: Color(0xFF66B8FF))))),
        const Text('Live API usage may have quotas or costs. Do not share your key. A production release should use short-lived server tokens instead of a permanent key on the device.', style: TextStyle(color: Color(0xFF8EA8C4), fontSize: 11)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(onPressed: () async { await _liveVoice.saveApiKey(controller.text); if (mounted) setState(() => _apiConfigured = controller.text.trim().isNotEmpty); if (ctx.mounted) Navigator.pop(ctx); }, child: const Text('Save')),
      ],
    ));
    controller.dispose();
  }
  Future<void> _beginListening() async {
    if (!_liveMode || _busy || _speaking || !mounted) return;
    final available = await _speech.initialize(
      onStatus: (s) {
        if (!mounted) return;
        if (s == 'done' || s == 'notListening') {
          setState(() => _listening = false);
          if (_liveMode && !_busy && !_speaking) _restartListening();
        }
      },
      onError: (_) {
        if (!mounted) return;
        setState(() { _listening = false; _status = 'Microphone unavailable'; });
      },
    );
    if (!available) {
      if (mounted) setState(() { _liveMode = false; _status = 'Allow microphone access to start Live'; });
      return;
    }
    if (!mounted || !_liveMode) return;
    setState(() { _listening = true; _status = 'Listening'; });
    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;
        setState(() => _heard = result.recognizedWords);
        if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
          _speech.stop();
          setState(() => _listening = false);
          _execute(result.recognizedWords);
        }
      },
      listenFor: const Duration(seconds: 45),
      pauseFor: const Duration(seconds: 5),
      partialResults: true,
      cancelOnError: false,
    );
  }
  void _restartListening() {
    Future.delayed(const Duration(milliseconds: 550), () {
      if (mounted && _liveMode && !_busy && !_speaking && !_listening) _beginListening();
    });
  }
  Future<void> _manualMic() async {
    if (_liveMode) { await _endLive(); return; }
    setState(() => _liveMode = true);
    await _beginListening();
  }

  Future<void> _say(String value) async {
    if (!mounted) return;
    setState(() { _reply = value; _status = 'Speaking'; _speaking = true; });
    await _tts.stop();
    await _tts.speak(value);
    if (!_liveMode && mounted) setState(() { _speaking = false; _status = 'Ready when you are'; });
  }

  Future<void> _execute([String? command]) async {
    final words = (command ?? _input.text).trim();
    if (words.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _status = 'Thinking'; _heard = words; _input.clear(); });
    try {
      final lower = words.toLowerCase();
      if (lower.contains('what is on my screen') || lower.contains('read my screen') || lower.contains('understand my screen')) {
        if (!_accessibility) {
          await _say('Screen awareness is off. I’ll open Android accessibility settings. Enable JARVIS only if you want me to read visible screen text.');
          await _bridge.openAccessibilitySettings();
          await _refreshPermission();
        } else {
          final summary = await _bridge.getScreenSummary();
          _screen = summary;
          await _say(summary.isEmpty ? 'I cannot see readable text on the current screen.' : summary.length > 700 ? summary.substring(0, 700) : summary);
        }
      } else if (lower.contains('accessibility') || lower.contains('screen permission')) {
        await _bridge.openAccessibilitySettings();
        await _say('Android accessibility settings are open. Enable JARVIS only if you want screen reading.');
      } else if (lower.contains('open settings')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'settings'}); await _say('Opening Settings.');
      } else if (lower.contains('open camera')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'camera'}); await _say('Opening Camera.');
      } else if (lower.contains('open wifi') || lower.contains('wifi settings')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'wifi'}); await _say('Opening Wi-Fi settings.');
      } else if (lower.contains('open bluetooth') || lower.contains('bluetooth settings')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'bluetooth'}); await _say('Opening Bluetooth settings.');
      } else if (lower.contains('open browser') || lower.contains('open internet')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'browser'}); await _say('Opening your browser.');
      } else if (lower.contains('open youtube')) {
        await _channel.invokeMethod('openApp', {'packageName': 'com.google.android.youtube'}); await _say('Opening YouTube.');
      } else if (lower.contains('open maps')) {
        await _channel.invokeMethod('openApp', {'packageName': 'com.google.android.apps.maps'}); await _say('Opening Maps.');
      } else if (lower.contains('open gmail')) {
        await _channel.invokeMethod('openApp', {'packageName': 'com.google.android.gm'}); await _say('Opening Gmail.');
      } else if (lower.contains('open messages')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'messages'}); await _say('Opening Messages.');
      } else if (lower.contains('open phone') || lower.contains('open dialer')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'phone'}); await _say('Opening the phone app.');
      } else if (lower.contains('time')) {
        await _say('The time is ${TimeOfDay.now().format(context)}.');
      } else if (lower.contains('battery')) {
        final level = await _channel.invokeMethod<int>('getBatteryLevel');
        await _say(level == null ? 'I could not read the battery level.' : 'Your battery is at $level percent.');
      } else if (_liveVoice.isConnected) {
        _liveVoice.sendText(words);
        _reply = 'I’m working on that, Sir.';
      } else {
        await _say('Connect Gemini Live in settings for general AI conversation, Sir.');
      }
    } on PlatformException catch (e) {
      await _say(e.message ?? 'Android could not complete that action.');
    } catch (_) {
      await _say('I could not complete that request. Please check the required Android permission.');
    } finally {
      if (mounted) { setState(() { _busy = false; if (!_speaking && !_listening) _status = _liveMode ? 'Listening for you' : 'Ready when you are'; });  }
    }
  }

  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF050B16),
    body: Stack(children: [
      const Positioned(top: -150, left: -110, child: _GlowBlob(color: Color(0xFF124E91), size: 330)),
      const Positioned(bottom: -180, right: -100, child: _GlowBlob(color: Color(0xFF073B65), size: 350)),
      SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(22, 14, 18, 8), child: Row(children: [
          Container(width: 42, height: 42, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _blue.withOpacity(.55)), color: const Color(0xFF102A49)), child: const Icon(Icons.blur_on_rounded, color: _blue, size: 25)),
          const SizedBox(width: 12),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('J.A.R.V.I.S.', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 2.3)),
            Text('PERSONAL AI', style: TextStyle(color: Color(0xFF83A9CF), fontSize: 9, letterSpacing: 2.1)),
          ])),
          IconButton(onPressed: _showApiKeySettings, icon: Icon(_apiConfigured ? Icons.cloud_done_outlined : Icons.cloud_off_outlined, color: _apiConfigured ? _cyan : const Color(0xFF8297B2)), tooltip: 'Gemini Live settings'),
          IconButton(onPressed: _refreshPermission, icon: Icon(_accessibility ? Icons.visibility : Icons.visibility_off_outlined, color: _accessibility ? _cyan : const Color(0xFF8297B2)), tooltip: 'Screen awareness permission'),
        ])),
        const Spacer(flex: 2),
        SizedBox(width: 280, height: 280, child: AnimatedBuilder(animation: Listenable.merge([_orb, _rings]), builder: (_, __) {
          final v = _orb.value;
          return Stack(alignment: Alignment.center, children: [
            Transform.rotate(angle: _rings.value * 6.283, child: Container(width: 258, height: 258, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _blue.withOpacity(.10), width: 1), gradient: SweepGradient(colors: [Colors.transparent, _cyan.withOpacity(.16), Colors.transparent, _blue.withOpacity(.10), Colors.transparent])))),
            Container(width: 220 + v * 13, height: 220 + v * 13, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _blue.withOpacity(.13 + v * .10)), boxShadow: [BoxShadow(color: _blue.withOpacity(_active ? .18 + v * .13 : .10), blurRadius: 45 + v * 24, spreadRadius: 5 + v * 5)])),
            Container(width: 174 + v * (_active ? 20 : 8), height: 174 + v * (_active ? 20 : 8), decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [const Color(0xFFB8E9FF), const Color(0xFF4CAFFF), const Color(0xFF1761B9), const Color(0xFF0B2445)], stops: const [0, .22, .62, 1]), boxShadow: [BoxShadow(color: _cyan.withOpacity(.24), blurRadius: 38, spreadRadius: 3)])),
            Icon(_speaking ? Icons.graphic_eq_rounded : _listening ? Icons.multitrack_audio_rounded : Icons.auto_awesome_rounded, color: Colors.white, size: 66),
          ]);
        })),
        const SizedBox(height: 18),
        Text(_listening ? 'I’M LISTENING' : _speaking ? 'JARVIS IS SPEAKING' : _busy ? 'THINKING' : 'J.A.R.V.I.S.', style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: 2.8)),
        const SizedBox(height: 8),
        Text(_status, style: const TextStyle(color: Color(0xFF8DA9C8), fontSize: 13)),
        const Spacer(),
        if (_heard.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 28), child: Text('“$_heard”', maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFB6CDE5), fontSize: 13, height: 1.45))),
        Padding(padding: const EdgeInsets.fromLTRB(24, 12, 24, 12), child: ClipRRect(borderRadius: BorderRadius.circular(24), child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17), decoration: BoxDecoration(color: const Color(0xFF13243A).withOpacity(.76), borderRadius: BorderRadius.circular(24), border: Border.all(color: _blue.withOpacity(.20))), child: Text(_reply, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFE1F0FF), fontSize: 14, height: 1.5))))),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _smallControl(Icons.keyboard_rounded, 'Type', () => _showTextInput()),
          const SizedBox(width: 28),
          GestureDetector(onTap: _toggleLive, child: AnimatedContainer(duration: const Duration(milliseconds: 250), width: 78, height: 78, decoration: BoxDecoration(shape: BoxShape.circle, color: _liveMode ? const Color(0xFFB63D58) : const Color(0xFF1675D1), border: Border.all(color: Colors.white.withOpacity(.28), width: 1.5), boxShadow: [BoxShadow(color: (_liveMode ? const Color(0xFFFF476D) : _blue).withOpacity(.35), blurRadius: 25, spreadRadius: 2)]), child: Icon(_liveMode ? Icons.call_end_rounded : Icons.mic_rounded, color: Colors.white, size: 31))),
          const SizedBox(width: 28),
          _smallControl(Icons.stop_circle_outlined, 'End', _endLive),
        ]),
        const SizedBox(height: 10),
        Text(_liveMode ? 'GEMINI LIVE  •  TAP RED TO END' : (_apiConfigured ? 'TAP THE MIC TO START LIVE AI' : 'ADD GEMINI KEY TO ENABLE LIVE AI'), style: const TextStyle(color: Color(0xFF6485A9), fontSize: 9, letterSpacing: 1.5)),
        const SizedBox(height: 24),
      ])),
    ]),
  );

  Widget _smallControl(IconData icon, String label, VoidCallback action) => InkWell(onTap: action, borderRadius: BorderRadius.circular(18), child: SizedBox(width: 58, child: Column(children: [Icon(icon, color: const Color(0xFF9DB9D8), size: 23), const SizedBox(height: 6), Text(label, style: const TextStyle(color: Color(0xFF8DA9C8), fontSize: 10))])));
  Future<void> _showTextInput() async {
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: const Color(0xFF101F34), shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))), builder: (ctx) => Padding(padding: EdgeInsets.fromLTRB(20, 22, 20, MediaQuery.of(ctx).viewInsets.bottom + 24), child: Row(children: [
      Expanded(child: TextField(controller: _input, autofocus: true, style: const TextStyle(color: Colors.white), onSubmitted: (_) { Navigator.pop(ctx); _execute(); }, decoration: InputDecoration(hintText: 'Message JARVIS…', hintStyle: const TextStyle(color: Color(0xFF8299B5)), filled: true, fillColor: const Color(0xFF1A304C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none)))),
      const SizedBox(width: 10), IconButton.filled(onPressed: () { Navigator.pop(ctx); _execute(); }, icon: const Icon(Icons.arrow_upward), style: IconButton.styleFrom(backgroundColor: const Color(0xFF1675D1))),
    ])));
  }
}

class _GlowBlob extends StatelessWidget {
  final Color color; final double size;
  const _GlowBlob({required this.color, required this.size});
  @override Widget build(BuildContext context) => IgnorePointer(child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 55, sigmaY: 55), child: Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: color.withOpacity(.28)))));
}
