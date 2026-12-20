import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';

void main() => runApp(const ZoundApp());

class ZoundApp extends StatelessWidget {
  const ZoundApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Zound',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorSchemeSeed: const Color(0xFF6C4DFF),
        ),
        home: const Shell(),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int i = 0;
  static const titles = ['Главная', 'Поиск', 'Библиотека', 'Профиль'];

  @override
  Widget build(BuildContext context) {
    final bar = NavigationBar(
      selectedIndex: i,
      onDestinationSelected: (v) => setState(() => i = v),
      backgroundColor:
          Platform.isIOS ? const Color(0x14FFFFFF) : null,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Главная'),
        NavigationDestination(icon: Icon(Icons.search), label: 'Поиск'),
        NavigationDestination(icon: Icon(Icons.library_music_outlined), label: 'Библиотека'),
        NavigationDestination(icon: Icon(Icons.person_outline), label: 'Профиль'),
      ],
    );
    return Scaffold(
      extendBody: Platform.isIOS,
      body: Center(child: Text(titles[i], style: const TextStyle(fontSize: 28))),
      bottomNavigationBar: Platform.isIOS
          ? ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                child: bar,
              ),
            )
          : bar,
    );
  }
}
