// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme.dart';
import 'screens/image_screen.dart';
import 'screens/text_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Lock to portrait on phones; allow both on tablets
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  // Make status bar transparent so our dark bg shows through
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const OwoBossApp());
}

class OwoBossApp extends StatelessWidget {
  const OwoBossApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OwO Boss Command Generator',
      theme: AppTheme.dark,
      debugShowCheckedModeBanner: false,
      home: const _Home(),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Row(children: [
            // App icon / logo area
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                color: AppTheme.accent.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.accent.withValues(alpha: 0.4)),
              ),
              child: const Icon(Icons.catching_pokemon,
                  color: AppTheme.accent, size: 18),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('OwO Boss Generator',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                Text('Made by Hassaan',
                    style: TextStyle(fontSize: 10, color: AppTheme.textMut)),
              ],
            ),
          ]),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.camera_alt_outlined, size: 18),
                  text: 'Image Mode'),
              Tab(icon: Icon(Icons.text_snippet_outlined, size: 18),
                  text: 'Text Mode'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            ImageScreen(),
            TextScreen(),
          ],
        ),
      ),
    );
  }
}
