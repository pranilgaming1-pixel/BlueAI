import 'package:flutter/material.dart';
import 'features/nova/nova_home.dart';

class BlueTuneApp extends StatelessWidget {
  const BlueTuneApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'NOVA AI',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: const Color(0xFF070D19), colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3987F5), brightness: Brightness.dark), useMaterial3: true),
    home: const _LaunchScreen(),
  );
}
class _LaunchScreen extends StatefulWidget {
  const _LaunchScreen();
  @override State<_LaunchScreen> createState() => _LaunchScreenState();
}
class _LaunchScreenState extends State<_LaunchScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);
  @override void initState() { super.initState(); Future.delayed(const Duration(milliseconds: 1600), () { if (mounted) Navigator.of(context).pushReplacement(PageRouteBuilder(pageBuilder: (_, __, ___) => const NovaHome(), transitionDuration: const Duration(milliseconds: 550), transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child))); }); }
  @override void dispose() { _controller.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(backgroundColor: const Color(0xFF070D19), body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    AnimatedBuilder(animation: _controller, builder: (_, __) { final v = _controller.value; return Transform.scale(scale: .94 + v * .09, child: Container(width: 116, height: 116, decoration: BoxDecoration(shape: BoxShape.circle, gradient: const RadialGradient(colors: [Color(0xFF82C7FF), Color(0xFF1761C5), Color(0xFF10213D)]), boxShadow: [BoxShadow(color: const Color(0xFF3987F5).withOpacity(.2 + v * .25), blurRadius: 25 + v * 20, spreadRadius: 3)]), child: const Icon(Icons.auto_awesome, color: Colors.white, size: 58))); }),
    const SizedBox(height: 24), const Text('NOVA AI', style: TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w800, letterSpacing: 3)),
    const SizedBox(height: 8), const Text('YOUR PHONE. YOUR AI.', style: TextStyle(color: Color(0xFF8BAAD8), fontSize: 10, letterSpacing: 2.4)),
  ])));
}
