// FieldWatch — the game, as it ships.
//
// Deliberately does NOT import the editor: keeping it out of this file's
// imports is what keeps it out of a release build (`just check` proves it).
// To author levels, run the editor instead:
//
//     just game run --editor

import 'package:flutter/material.dart';

import 'game/game_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FieldwatchGameApp());
}

/// The application.
class FieldwatchGameApp extends StatelessWidget {
  const FieldwatchGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FieldWatch',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Roboto'),
      home: const Scaffold(backgroundColor: Color(0xFF1F1A2E), body: GameApp()),
    );
  }
}
