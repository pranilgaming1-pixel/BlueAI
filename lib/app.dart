import 'package:flutter/material.dart';
import 'features/home/presentation/app_shell.dart';

class BlueTuneApp extends StatelessWidget {
  const BlueTuneApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFFFF3155);
    return MaterialApp(
      title: 'BlueTune',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF08090D),
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
          surface: const Color(0xFF17191F),
        ),
        useMaterial3: true,
      ),
      home: const AppShell(),
    );
  }
}
