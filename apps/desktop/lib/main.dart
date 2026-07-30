/// EchoNote Desktop (v1). Stand M7: Projekte, Transkript, Suche,
/// Zusammenfassung, Export und sicheres Löschen. Die Aufnahme-UI folgt; die
/// Engines darunter sind bereits echt.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';

import 'projects_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(const ProviderScope(child: EchoNoteApp()));
}

class EchoNoteApp extends StatelessWidget {
  const EchoNoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EchoNote',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
      home: const ProjectsPage(),
    );
  }
}
