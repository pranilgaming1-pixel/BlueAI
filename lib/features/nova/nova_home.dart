import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../phone_control/phone_control_bridge.dart';

class NovaHome extends StatefulWidget {
  const NovaHome({super.key});
  @override State<NovaHome> createState() => _NovaHomeState();
}

class _NovaHomeState extends State<NovaHome> with SingleTickerProviderStateMixin {
  static const _channel = MethodChannel('nova/phone_control');
  final _bridge = PhoneControlBridge();
  final _input = TextEditingController();
  final _speech = stt.SpeechToText();
  final _tts = FlutterTts();
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);
  String _reply = 'Hello. I’m NOVA. What can I help you do?';
  String _status = 'Your personal AI assistant';
  String _screen = '';
  bool _listening = false;
  bool _busy = false;
  bool _accessibility = false;

  @override void initState() { super.initState(); _setup(); }
  Future<void> _setup() async {
    await _tts.setLanguage('en-GB');
    await _tts.setSpeechRate(0.46);
    await _refreshPermission();
  }
  Future<void> _refreshPermission() async {
    final enabled = await _bridge.isAccessibilityEnabled();
    if (mounted) setState(() => _accessibility = enabled);
  }
  @override void dispose() { _pulse.dispose(); _input.dispose(); _speech.stop(); _tts.stop(); super.dispose(); }

  Future<void> _listen() async {
    if (_listening) { await _speech.stop(); if (mounted) setState(() => _listening = false); return; }
    final available = await _speech.initialize(onStatus: (s) { if (s == 'done' || s == 'notListening') { if (mounted) setState(() => _listening = false); } }, onError: (_) { if (mounted) setState(() { _listening = false; _status = 'Voice recognition unavailable'; }); });
    if (!available) { _message('Voice recognition is not available. Check microphone permission and try again.'); return; }
    if (mounted) setState(() { _listening = true; _status = 'Listening…'; });
    await _speech.listen(onResult: (result) {
      if (mounted) setState(() => _input.text = result.recognizedWords);
      if (result.finalResult) { _listenDone(result.recognizedWords); }
    }, listenFor: const Duration(seconds: 20), pauseFor: const Duration(seconds: 3));
  }
  Future<void> _listenDone(String words) async {
    if (mounted) setState(() => _listening = false);
    if (words.trim().isNotEmpty) await _execute(words);
  }

  void _message(String value) {
    if (!mounted) return;
    setState(() { _reply = value; _status = 'Ready'; });
    _tts.speak(value);
  }

  Future<void> _execute([String? command]) async {
    final text = (command ?? _input.text).trim();
    if (text.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _status = 'Thinking…'; });
    try {
      final lower = text.toLowerCase();
      if (lower.contains('what is on my screen') || lower.contains('read my screen') || lower.contains('understand my screen')) {
        if (!_accessibility) {
          _message('Please enable NOVA screen awareness first. I’ll open the accessibility settings.');
          await _bridge.openAccessibilitySettings();
          await _refreshPermission();
        } else {
          final summary = await _bridge.getScreenSummary();
          setState(() => _screen = summary);
          _message(summary.length > 700 ? summary.substring(0, 700) : summary);
        }
      } else if (lower.contains('accessibility') || lower.contains('screen permission')) {
        await _bridge.openAccessibilitySettings();
        _message('Android accessibility settings are open. Enable NOVA only if you want screen reading.');
      } else if (lower.contains('open settings')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'settings'});
        _message('Opening Settings.');
      } else if (lower.contains('open camera')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'camera'});
        _message('Opening Camera.');
      } else if (lower.contains('open wifi') || lower.contains('wifi settings')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'wifi'});
        _message('Opening Wi-Fi settings.');
      } else if (lower.contains('open bluetooth') || lower.contains('bluetooth settings')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'bluetooth'});
        _message('Opening Bluetooth settings.');
      } else if (lower.contains('open browser') || lower.contains('open internet')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'browser'});
        _message('Opening your browser.');
      } else if (lower.contains('open youtube')) {
        await _channel.invokeMethod('openApp', {'packageName': 'com.google.android.youtube'});
        _message('Opening YouTube if it is installed.');
      } else if (lower.contains('open maps')) {
        await _channel.invokeMethod('openApp', {'packageName': 'com.google.android.apps.maps'});
        _message('Opening Maps if it is installed.');
      } else if (lower.contains('open gmail')) {
        await _channel.invokeMethod('openApp', {'packageName': 'com.google.android.gm'});
        _message('Opening Gmail if it is installed.');
      } else if (lower.contains('open messages')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'messages'});
        _message('Opening Messages.');
      } else if (lower.contains('open phone') || lower.contains('open dialer')) {
        await _channel.invokeMethod('openSystemFeature', {'feature': 'phone'});
        _message('Opening the phone app.');
      } else if (lower.contains('time')) {
        final now = TimeOfDay.now();
        _message('The time is ${now.format(context)}.');
      } else if (lower.contains('battery')) {
        final level = await _channel.invokeMethod<int>('getBatteryLevel');
        _message(level == null ? 'I could not read the battery level.' : 'Your battery is at $level percent.');
      } else {
        _message('I can open Settings, Camera, Wi-Fi, Bluetooth, Browser, Phone, Messages, YouTube, Maps and Gmail. I can also read visible screen labels when you enable screen awareness. More AI reasoning and app actions are being added.');
      }
    } on PlatformException catch (e) {
      _message(e.message ?? 'Android could not complete that action.');
    } catch (_) {
      _message('I could not complete that request. Please check the required Android permission.');
    } finally {
      if (mounted) setState(() { _busy = false; _status = 'Ready when you are'; });
    }
  }

  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF070D19),
    body: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(22, 16, 22, 10), child: Row(children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0xFF153C70), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.auto_awesome, color: Color(0xFF8DC5FF))),
        const SizedBox(width: 12),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('NOVA AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 17)),
          Text('YOUR ANDROID AI ASSISTANT', style: TextStyle(color: Color(0xFF7896BE), fontSize: 9, letterSpacing: 1.4)),
        ])),
        IconButton(onPressed: _refreshPermission, icon: const Icon(Icons.shield_outlined, color: Color(0xFF8DC5FF)), tooltip: 'Refresh permissions'),
      ])),
      const Spacer(),
      AnimatedBuilder(animation: _pulse, builder: (_, __) {
        final scale = 1 + _pulse.value * (_listening ? .12 : .035);
        return Transform.scale(scale: scale, child: Container(width: 190, height: 190, decoration: BoxDecoration(shape: BoxShape.circle, gradient: const RadialGradient(colors: [Color(0xFF79C2FF), Color(0xFF236CC6), Color(0xFF102341)]), boxShadow: [BoxShadow(color: const Color(0xFF268BFF).withOpacity(.12 + _pulse.value * .17), blurRadius: 35 + _pulse.value * 25, spreadRadius: 4 + _pulse.value * 7)]), child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 88)));
      }),
      const SizedBox(height: 28),
      Text(_listening ? 'I’M LISTENING' : _busy ? 'WORKING' : 'NOVA', style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w700, letterSpacing: 3)),
      const SizedBox(height: 7),
      Text(_status, style: const TextStyle(color: Color(0xFF8BA8CE), fontSize: 13)),
      const SizedBox(height: 24),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: Container(width: double.infinity, padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: const Color(0xFF101C30), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF24466F))), child: Text(_reply, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFD8E9FF), fontSize: 14, height: 1.5)))),
      if (_screen.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(22, 10, 22, 0), child: Text(_screen, maxLines: 5, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF7896BE), fontSize: 10))),
      const Spacer(),
      Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 10), child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
        _quick('Open settings', Icons.settings),
        _quick('Open camera', Icons.camera_alt),
        _quick('Battery', Icons.battery_full),
        _quick('Read my screen', Icons.visibility),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 18), child: Row(children: [
        Expanded(child: TextField(controller: _input, style: const TextStyle(color: Colors.white), textInputAction: TextInputAction.send, onSubmitted: (_) => _execute(), decoration: InputDecoration(hintText: 'Ask NOVA to do something…', hintStyle: const TextStyle(color: Color(0xFF7087A7)), filled: true, fillColor: const Color(0xFF14243B), border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)))),
        const SizedBox(width: 8),
        IconButton.filled(onPressed: _busy ? null : _execute, style: IconButton.styleFrom(backgroundColor: const Color(0xFF2878D8), foregroundColor: Colors.white), icon: const Icon(Icons.arrow_upward)),
        const SizedBox(width: 5),
        GestureDetector(onTap: _listen, child: AnimatedContainer(duration: const Duration(milliseconds: 220), width: 52, height: 52, decoration: BoxDecoration(shape: BoxShape.circle, color: _listening ? const Color(0xFFB33C56) : const Color(0xFF2878D8), boxShadow: [BoxShadow(color: const Color(0xFF2878D8).withOpacity(.25), blurRadius: 16)]), child: Icon(_listening ? Icons.stop : Icons.mic, color: Colors.white))),
      ])),
    ])),
  );

  Widget _quick(String label, IconData icon) => ActionChip(avatar: Icon(icon, size: 15, color: const Color(0xFF9BCBFF)), label: Text(label, style: const TextStyle(color: Color(0xFFD9E9FF), fontSize: 11)), backgroundColor: const Color(0xFF14243B), side: const BorderSide(color: Color(0xFF29496F)), onPressed: () => _execute(label));
}
