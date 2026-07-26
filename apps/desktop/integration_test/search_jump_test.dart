/// M5-ABNAHME: Suche in der **echten App**, Sprung über den **M4-Pfad**.
///
/// Prüft die Naht, die M5 gefährdet: Ein Treffer trägt nur eine segment-relative
/// `audioRef`. Landet der Sprung in der falschen Datei oder an der Segmentzeit
/// statt der Gesamtzeit, fällt das nur beim echten Abspielen auf.
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/search_view.dart';
import 'package:echonote/transcript_page.dart';
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:media_kit/media_kit.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';
String get _sourceAudio => '$_cache/audio/slice_10min.wav';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  late Directory tmp;
  late EchoNoteDatabase db;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_m5_');
    final audioDir = Directory('${tmp.path}/audio')..createSync(recursive: true);

    for (final (i, startSec) in [(1, 60), (2, 80)]) {
      final r = await Process.run('ffmpeg', [
        '-hide_banner', '-loglevel', 'error', '-y',
        '-ss', '$startSec', '-t', '20', '-i', _sourceAudio,
        '-ar', '16000', '-ac', '1',
        '-c:a', 'libopus', '-b:a', '24k', '-application', 'voip',
        '${audioDir.path}/part_000$i.opus',
      ]);
      expect(r.exitCode, 0);
    }

    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p1'),
      name: 'Vorlesung',
      createdAt: DateTime(2026),
      storagePath: tmp.path,
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: const RecordingId('r1'),
      projectId: const ProjectId('p1'),
      title: 'Mittelalterliche Philosophie',
      startedAt: DateTime(2026),
    ));

    final segments = DriftSegmentRepository(db);
    await segments.upsert(Segment(
      id: const SegmentId('s1'),
      recordingId: const RecordingId('r1'),
      index: 1,
      filePath: '${audioDir.path}/part_0001.opus',
      startMs: 0,
      endMs: 20000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));
    await segments.upsert(Segment(
      id: const SegmentId('s2'),
      recordingId: const RecordingId('r1'),
      index: 2,
      filePath: '${audioDir.path}/part_0002.opus',
      startMs: 20000,
      endMs: 40000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));

    await DriftTranscriptRepository(db).upsertSentences(const [
      TranscriptSentence(
        id: SentenceId('s1_0'),
        recordingId: RecordingId('r1'),
        segmentId: SegmentId('s1'),
        text: 'Drei mittelalterliche Philosophen bitte.',
        startMs: 2000,
        endMs: 5000,
        confidence: 0.93,
        audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 2000),
      ),
      // Der kritische Treffer: Kompositum, und er liegt in Segment 2.
      TranscriptSentence(
        id: SentenceId('s2_0'),
        recordingId: RecordingId('r1'),
        segmentId: SegmentId('s2'),
        text: 'Das Zeitquantum beträgt zwanzig Millisekunden.',
        startMs: 30000,
        endMs: 33000,
        confidence: 0.91,
        audioRef: AudioRef(segmentId: SegmentId('s2'), offsetMs: 10000),
      ),
    ]);
  });

  tearDownAll(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  ProviderContainer? container;

  Future<void> pumpApp(WidgetTester tester) async {
    container = ProviderContainer(overrides: [
      configProvider.overrideWithValue(EchoNoteConfig(
        storageDir: tmp.path,
        whisperBinary: '$_cache/whisper.cpp/build/bin/whisper-cli',
        whisperModel: '$_cache/models/ggml-large-v3-turbo.bin',
        vadModel: '$_cache/models/ggml-silero-v5.1.2.bin',
        llamaBinary: '$_cache/llama.cpp/build/bin/llama-cli',
        llmModel: '$_cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf',
      )),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container!,
      child: const MaterialApp(
        home: TranscriptPage(recordingId: RecordingId('r1')),
      ),
    ));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byKey(const Key('toggle-search')).evaluate().isNotEmpty) break;
    }
  }

  Future<void> search(WidgetTester tester, String term) async {
    await tester.tap(find.byKey(const Key('toggle-search')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('search-field')), term);
    // Debounce + Abfrage über beide Indizes abwarten.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byType(SearchHitTile).evaluate().isNotEmpty) break;
    }
  }

  testWidgets('Kompositum-Suche findet den Satz in der echten App',
      (tester) async {
    await pumpApp(tester);
    await search(tester, 'Quantum');

    expect(find.byKey(const Key('hit-s2_0')), findsOneWidget,
        reason: '„Quantum" muss „Zeitquantum" finden — über den Trigram-Index');
  });

  testWidgets('Umlaut-Faltung wirkt in der echten App', (tester) async {
    await pumpApp(tester);
    await search(tester, 'mittelalterliche');
    expect(find.byKey(const Key('hit-s1_0')), findsOneWidget);
  });

  testWidgets(
      'SEGMENTGRENZE: Klick auf den Treffer springt über den M4-Pfad an die '
      'richtige Stelle in Segment 2', (tester) async {
    await pumpApp(tester);
    await search(tester, 'Quantum');

    final player = container!.read(audioPlayerProvider);
    await tester.tap(find.byKey(const Key('hit-s2_0')));
    await tester.pump();
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (player.current.playing) break;
    }

    expect(player.current.segmentId, const SegmentId('s2'),
        reason: 'der Treffer liegt in der zweiten Segmentdatei');
    expect(
      player.current.absoluteMs,
      closeTo(30000, 1500),
      reason: 'Gesamtzeit 30 s. Läge hier ~10000, wäre der Segment-Offset '
          'vergessen; läge sie ~50000, wäre die Gesamtzeit als Datei-Offset '
          'benutzt worden — beides derselbe Fehler wie in M4.',
    );

    // Nach dem Sprung ist die Suche geschlossen und das Transkript sichtbar.
    expect(find.byKey(const Key('search-field')), findsNothing);
  });

  testWidgets('Suche ohne Treffer meldet das klar', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('toggle-search')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('search-field')), 'Quantenverschraenkung');
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('Keine Treffer'), findsOneWidget);
  });
}
