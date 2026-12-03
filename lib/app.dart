import 'package:flutter/material.dart';
import 'features/nova/nova_home.dart';

class BlueTuneApp extends StatelessWidget {
  const BlueTuneApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'J.A.R.V.I.S.',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF050B16),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3987F5), brightness: Brightness.dark),
      useMaterial3: true,
    ),
    home: const _LaunchScreen(),
  );
}
class _LaunchScreen extends StatefulWidget {
  const _LaunchScreen();
  @override State<_LaunchScreen> createState() => _LaunchScreenState();
}
class _LaunchScreenState extends State<_LaunchScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700))..repeat(reverse: true);
  @override void initState() { super.initState(); Future.delayed(const Duration(milliseconds: 1400), () { if (mounted) Navigator.of(context).pushReplacement(PageRouteBuilder(pageBuilder: (_, __, ___) => const NovaHome(), transitionDuration: const Duration(milliseconds: 650), transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child))); }); }
  @override void dispose() { _controller.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(backgroundColor: const Color(0xFF050B16), body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    AnimatedBuilder(animation: _controller, builder: (_, __) { final v = _controller.value; return Transform.scale(scale: .94 + v * .08, child: Container(width: 126, height: 126, decoration: BoxDecoration(shape: BoxShape.circle, gradient: const RadialGradient(colors: [Color(0xFFB8E9FF), Color(0xFF368FE8), Color(0xFF0A2850)]), boxShadow: [BoxShadow(color: const Color(0xFF3987F5).withOpacity(.2 + v * .25), blurRadius: 30 + v * 20, spreadRadius: 4)]), child: const Icon(Icons.blur_on_rounded, color: Colors.white, size: 65))); }),
    const SizedBox(height: 28), const Text('J.A.R.V.I.S.', style: TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w800, letterSpacing: 3.5)),
    const SizedBox(height: 9), const Text('JUST A RATHER VERY INTELLIGENT SYSTEM', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8BAAD8), fontSize: 9, letterSpacing: 1.8)),
  ])));
}
