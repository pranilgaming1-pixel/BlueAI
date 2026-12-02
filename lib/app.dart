import 'package:flutter/material.dart';
import 'features/home/presentation/app_shell.dart';

class BlueTuneApp extends StatelessWidget {
  const BlueTuneApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'BlueTune',
    debugShowCheckedModeBanner: false,
    themeMode: ThemeMode.system,
    theme: ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF3F6FC),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2878E8),
        brightness: Brightness.light,
      ),
      useMaterial3: true,
    ),
    darkTheme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF080D18),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF3987F5),
        brightness: Brightness.dark,
      ),
      useMaterial3: true,
    ),
    home: const _LaunchScreen(),
  );
}

class _LaunchScreen extends StatefulWidget {
  const _LaunchScreen();
  @override State<_LaunchScreen> createState()=>_LaunchScreenState();
}
class _LaunchScreenState extends State<_LaunchScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller=AnimationController(vsync:this,duration:const Duration(milliseconds:1500))..repeat(reverse:true);
  @override void initState(){super.initState();Future.delayed(const Duration(milliseconds:1900),(){if(mounted)Navigator.of(context).pushReplacement(PageRouteBuilder(pageBuilder:(_,__,___)=>const AppShell(),transitionDuration:const Duration(milliseconds:650),transitionsBuilder:(_,a,__,child)=>FadeTransition(opacity:a,child:child)));});}
  @override void dispose(){_controller.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:const Color(0xFF080D18),body:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
    AnimatedBuilder(animation:_controller,builder:(_,__) {final v=_controller.value;return Transform.scale(scale:0.90+Curves.elasticOut.transform(v)*0.15,child:Container(width:122,height:122,decoration:BoxDecoration(shape:BoxShape.circle,gradient:const RadialGradient(colors:[Color(0xFF75B7FF),Color(0xFF1761C5),Color(0xFF10213D)]),boxShadow:[BoxShadow(color:const Color(0xFF3987F5).withOpacity(0.25+v*0.35),blurRadius:24+v*30,spreadRadius:2+v*5)]),child:const Icon(Icons.graphic_eq_rounded,size:62,color:Colors.white)));}),
    const SizedBox(height:25),const Text('BlueTune',style:TextStyle(fontSize:30,fontWeight:FontWeight.w800,letterSpacing:1.2,color:Colors.white)),
    const SizedBox(height:7),const Text('MUSIC WITHOUT LIMITS',style:TextStyle(fontSize:10,letterSpacing:3,color:Color(0xFF8BAAD8))),
  ])));
}
