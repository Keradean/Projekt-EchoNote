/// M4-ABNAHME: die **echte App** gegen **echtes Audio** durchklicken.
///
/// Kein Fake-Player, keine Mock-DB: echte Opus-Segmente (wie M2 sie schreibt),
/// echte SQLite-Datei, echtes `media_kit`/libmpv, echte Widgets. Geprüft wird
/// genau die Naht, an der ein Fehler still danebenliegt: Klick auf einen Satz im
/// **zweiten** Segment muss die **Segmentdatei** an der **segment-relativen**
/// Position öffnen — nicht die Gesamtzeit an den Player geben.
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/transcript_page.dart';
import 'package:echonote/transcript_view.dart';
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

const _seg1Ms = 20000;
const _seg2Ms = 20000;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  late Directory tmp;
  late EchoNoteDatabase db;

  setUpAll(() async {
    // Der Test öffnet die DB bewusst zweimal (Seed + App-Provider).
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_m4_');
    final audioDir = Directory('${tmp.path}/audio')..createSync(recursive: true);

    // --- Zwei echte Opus-Segmente aus echtem Vorlesungsaudio ---
    for (final (i, startSec) in [(1, 60), (2, 80)]) {
      final r = await Process.run('ffmpeg', [
        '-hide_banner', '-loglevel', 'error', '-y',
        '-ss', '$startSec', '-t', '20', '-i', _sourceAudio,
        '-ar', '16000', '-ac', '1',
        '-c:a', 'libopus', '-b:a', '24k', '-application', 'voip',
        '${audioDir.path}/part_000$i.opus',
      ]);
      expect(r.exitCode, 0, reason: 'Testsegment $i konnte nicht erzeugt werden');
    }

    // --- Echte SQLite-Datei mit realistischem Datenbestand ---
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
      endMs: _seg1Ms,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));
    await segments.upsert(Segment(
      id: const SegmentId('s2'),
      recordingId: const RecordingId('r1'),
      index: 2,
      filePath: '${audioDir.path}/part_0002.opus',
      startMs: _seg1Ms,
      endMs: _seg1Ms + _seg2Ms,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));

    // Sätze: einer sicher in Segment 1, einer UNSICHER, einer in Segment 2.
    await DriftTranscriptRepository(db).upsertSentences([
      const TranscriptSentence(
        id: SentenceId('s1_0'),
        recordingId: RecordingId('r1'),
        segmentId: SegmentId('s1'),
        text: 'Drei mittelalterliche Philosophen bitte.',
        startMs: 2000,
        endMs: 5000,
        confidence: 0.93,
        audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 2000),
        model: 'whisper-large-v3-turbo',
      ),
      const TranscriptSentence(
        id: SentenceId('s1_1'),
        recordingId: RecordingId('r1'),
        segmentId: SegmentId('s1'),
        text: 'Er hat spätantike Erasmus',
        startMs: 8000,
        endMs: 10000,
        confidence: 0.22,
        audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 8000),
        isUncertain: true,
        model: 'whisper-large-v3-turbo',
      ),
      // Der kritische Fall: Gesamtzeit 30 s, aber nur 10 s in DIESE Datei hinein.
      const TranscriptSentence(
        id: SentenceId('s2_0'),
        recordingId: RecordingId('r1'),
        segmentId: SegmentId('s2'),
        text: 'Meister Eckart, das hört man nur in Deutschland.',
        startMs: 30000,
        endMs: 33000,
        confidence: 0.91,
        audioRef: AudioRef(segmentId: SegmentId('s2'), offsetMs: 10000),
        model: 'whisper-large-v3-turbo',
      ),
    ]);
  });

  tearDownAll(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  ProviderContainer? container;

  Future<void> pumpApp(WidgetTester tester) async {
    final overrides = [
      configProvider.overrideWithValue(EchoNoteConfig(
        storageDir: tmp.path,
        whisperBinary: '$_cache/whisper.cpp/build/bin/whisper-cli',
        whisperModel: '$_cache/models/ggml-large-v3-turbo.bin',
        vadModel: '$_cache/models/ggml-silero-v5.1.2.bin',
        llamaBinary: '$_cache/llama.cpp/build/bin/llama-cli',
        llmModel: '$_cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf',
      )),
    ];
    container = ProviderContainer(overrides: overrides);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container!,
        child: const MaterialApp(
          home: TranscriptPage(recordingId: RecordingId('r1')),
        ),
      ),
    );
    // Laden des Transkripts abwarten.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byType(SentenceTile).evaluate().isNotEmpty) break;
    }
  }

  testWidgets('Unsichere Stelle ist deutlich markiert, nicht dezent',
      (tester) async {
    await pumpApp(tester);

    // Sammelhinweis über der Liste
    expect(find.byKey(const Key('uncertainty-banner')), findsOneWidget);
    expect(find.textContaining('unsichere'), findsOneWidget);

    // Marker im geforderten Format am betroffenen Satz
    final marker = find.byKey(const Key('uncertain-marker-s1_1'));
    expect(marker, findsOneWidget);
    expect(
      (tester.widget<Text>(marker)).data,
      '[Unklare Passage 00:00:08]',
      reason: 'Format aus Kap. 11 muss exakt eingehalten werden',
    );

    // Sichtbarkeit: Warnfarbe + kräftige Kante, nicht ausgegraut
    final theme = Theme.of(tester.element(find.byType(TranscriptView)));
    final tile = tester.widget<Container>(
      find.descendant(
        of: find.byKey(const Key('sentence-s1_1')),
        matching: find.byType(Container),
      ).first,
    );
    final deco = tile.decoration! as BoxDecoration;
    expect(deco.color, isNotNull, reason: 'unsichere Zeile hat Warnfläche');
    expect((deco.border! as Border).left.width, 6,
        reason: 'kräftige linke Kante');
    expect((deco.border! as Border).left.color, theme.colorScheme.error);

    // Sichere Sätze tragen KEINE Markierung
    expect(find.byKey(const Key('uncertain-marker-s1_0')), findsNothing);
    expect(find.byKey(const Key('uncertain-marker-s2_0')), findsNothing);
  });

  testWidgets(
      'SEGMENTGRENZE: Klick auf Satz in Segment 2 öffnet die richtige Datei '
      'an der segment-relativen Position (echtes libmpv)', (tester) async {
    await pumpApp(tester);

    final player = container!.read(audioPlayerProvider);

    // Klick auf den Satz aus Segment 2 (Gesamtzeit 30 s, Datei-Offset 10 s).
    await tester.tap(find.byKey(const Key('sentence-s2_0')));
    await tester.pump();
    // Auf abgeschlossenen Sprung warten — `segmentId` allein taugt NICHT als
    // Signal: die Datei ist bereits offen, während der Seek noch läuft.
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (player.current.playing) break;
    }

    final state = player.current;
    expect(state.segmentId, const SegmentId('s2'),
        reason: 'die zweite Segmentdatei muss geöffnet sein');
    expect(
      state.absoluteMs,
      closeTo(30000, 1500),
      reason: 'Position auf der Gesamtzeitachse; läge hier ~10000, wäre der '
          'Segment-Offset vergessen worden — läge sie ~50000, wäre die '
          'Gesamtzeit fälschlich als Datei-Offset benutzt worden',
    );
  });

  testWidgets('Klick auf Satz in Segment 1 bleibt in Segment 1',
      (tester) async {
    await pumpApp(tester);
    final player = container!.read(audioPlayerProvider);

    await tester.tap(find.byKey(const Key('sentence-s1_0')));
    await tester.pump();
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (player.current.playing) break;
    }

    expect(player.current.segmentId, const SegmentId('s1'));
    expect(player.current.absoluteMs, closeTo(2000, 1500));
  });
}
