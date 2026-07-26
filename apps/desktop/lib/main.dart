/// EchoNote Desktop (v1). Stand M4: Transkript lesen, anhören, unsichere
/// Stellen erkennen. Aufnahme-UI folgt; die Engines darunter sind bereits echt.
library;

import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';

import 'transcript_page.dart';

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
      // v1-Provisorium: feste Aufnahme-ID, bis die Projektübersicht steht (M7).
      home: const TranscriptPage(recordingId: RecordingId('r1')),
    );
  }
}
