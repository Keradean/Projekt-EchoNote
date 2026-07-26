/// Visuelle Abnahme der Unsicherheits-Markierung (M4, Fokuspunkt 1).
///
/// Rendert die echte [TranscriptView] und legt das Ergebnis als Bild ab. Die
/// Markierung unsicherer Stellen ist die nutzerseitige Einlösung von „keine
/// Halluzinationen" — sie muss beim Draufschauen **sofort** auffallen. Genau das
/// lässt sich nur an einem Bild beurteilen, nicht an Widget-Assertions.
///
/// Bild neu erzeugen: `flutter test --update-goldens test/transcript_view_golden_test.dart`
library;

import 'package:echonote/transcript_view.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _sentences = <TranscriptSentence>[
  TranscriptSentence(
    id: SentenceId('a'),
    recordingId: RecordingId('r1'),
    segmentId: SegmentId('s1'),
    text: 'als Gruppe können Sie mir drei mittelalterliche Philosophen',
    startMs: 230,
    endMs: 10000,
    confidence: 0.80,
    audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 230),
  ),
  TranscriptSentence(
    id: SentenceId('b'),
    recordingId: RecordingId('r1'),
    segmentId: SegmentId('s1'),
    text: 'Er hat spätantige Errasen',
    startMs: 15000,
    endMs: 17000,
    confidence: 0.21,
    audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 15000),
    isUncertain: true,
  ),
  TranscriptSentence(
    id: SentenceId('c'),
    recordingId: RecordingId('r1'),
    segmentId: SegmentId('s2'),
    text: 'Meister Eckart, das hört man nur in Deutschland.',
    startMs: 30000,
    endMs: 33000,
    confidence: 0.91,
    audioRef: AudioRef(segmentId: SegmentId('s2'), offsetMs: 10000),
  ),
  TranscriptSentence(
    id: SentenceId('d'),
    recordingId: RecordingId('r1'),
    segmentId: SegmentId('s2'),
    text: 'typischerweise',
    startMs: 34000,
    endMs: 35000,
    confidence: 0.34,
    audioRef: AudioRef(segmentId: SegmentId('s2'), offsetMs: 14000),
    isUncertain: true,
  ),
];

void main() {
  testWidgets('Transkript-Ansicht: unsichere Stellen stechen hervor',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 460);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
      home: Scaffold(
        body: TranscriptView(
          sentences: _sentences,
          currentSentenceId: const SentenceId('c'),
          onJump: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(TranscriptView),
      matchesGoldenFile('goldens/transcript_view.png'),
    );
  });
}
