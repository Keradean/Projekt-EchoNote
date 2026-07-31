/// Diagnose-Panel (Punkt 3): die Zahlen und ihr Weg auf den Bildschirm.
///
/// Der Anlass ist eine Messung aus dem echten Gebrauch: An derselben leisen
/// Datei lieferte whisper.cpp mit VAD 4 Fragmente, ohne VAD 17 vollständige
/// Sätze — rund drei Viertel fielen weg, ohne dass man das der App ansehen
/// konnte (`docs/BEFUND-transkript-anzeige.md`). Geprüft wird deshalb genau
/// dieser Fall: viel Audio, wenig Sprache, formal fehlerfrei.
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/diagnostics.dart';
import 'package:echonote/diagnostics_view.dart';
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

const _recording = RecordingId('r1');

Segment _segment(String id, {required int fromMs, required int toMs}) => Segment(
      id: SegmentId(id),
      recordingId: _recording,
      index: 1,
      filePath: '/tmp/$id.opus',
      startMs: fromMs,
      endMs: toMs,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    );

TranscriptSentence _sentence(
  String segment,
  int i, {
  required int startMs,
  required int lengthMs,
  bool uncertain = false,
}) =>
    TranscriptSentence(
      id: SentenceId('${segment}_$i'),
      recordingId: _recording,
      segmentId: SegmentId(segment),
      text: 'Satz $i.',
      startMs: startMs,
      endMs: startMs + lengthMs,
      confidence: uncertain ? 0.2 : 0.9,
      audioRef: AudioRef(segmentId: SegmentId(segment), offsetMs: startMs),
      isUncertain: uncertain,
      model: 'whisper-large-v3-turbo',
    );

void main() {
  group('Rechnung', () {
    test('trennt hineingegangenes Audio von erkannter Sprache', () {
      // 300 s Audio, davon 60 s Sprache — die Zahl, um die es geht.
      final d = diagnose(
        segments: [_segment('s1', fromMs: 0, toMs: 300000)],
        sentences: [
          for (var i = 0; i < 6; i++)
            _sentence('s1', i, startMs: i * 10000, lengthMs: 10000),
        ],
      );

      expect(d.segments, 1);
      expect(d.transcribed, 1);
      expect(d.audioMs, 300000);
      expect(d.speechMs, 60000);
      expect(d.speechRatio, closeTo(0.2, 0.001));
      expect(d.sentences, 6);
      expect(d.models, ['whisper-large-v3-turbo']);
    });

    test('erkennt den stillen Fall: verarbeitet, aber ohne einen Satz', () {
      final d = diagnose(
        segments: [
          _segment('s1', fromMs: 0, toMs: 300000),
          _segment('s2', fromMs: 300000, toMs: 539000),
        ],
        sentences: [_sentence('s1', 0, startMs: 0, lengthMs: 4000)],
      );

      expect(d.transcribed, 2);
      expect(d.withoutSpeech, 1,
          reason: 'ein fertiges Segment ohne Satz ist genau der Fall, der '
              'bisher aussah wie „da war eben nichts"');
      expect(d.speechSuspiciouslyLow, isTrue);
    });

    test('normale Sprachdichte gilt nicht als auffällig', () {
      final d = diagnose(
        segments: [_segment('s1', fromMs: 0, toMs: 100000)],
        sentences: [
          for (var i = 0; i < 8; i++)
            _sentence('s1', i, startMs: i * 10000, lengthMs: 9000),
        ],
      );

      expect(d.speechRatio, closeTo(0.72, 0.01));
      expect(d.speechSuspiciouslyLow, isFalse,
          reason: 'sonst stünde die Warnung bei jeder Aufnahme und hieße nichts '
              'mehr');
    });

    test('zählt Fehlversuche und gescheiterte Segmente', () {
      final d = diagnose(
        segments: [
          Segment(
            id: const SegmentId('s1'),
            recordingId: _recording,
            index: 1,
            filePath: '/tmp/s1.opus',
            startMs: 0,
            endMs: 60000,
            finalized: true,
            transcriptionStatus: TranscriptionStatus.deadLetter,
            transcriptionAttempts: 3,
          ),
        ],
        sentences: const [],
      );

      expect(d.failed, 1);
      expect(d.attempts, 3);
      expect(d.hasErrors, isTrue);
      expect(d.models, isEmpty);
    });
  });

  group('Anzeige am echten Bestand', () {
    late Directory tmp;
    late EchoNoteDatabase db;
    late ProviderContainer container;

    /// Der Fall aus dem Befund, maßstabsgetreu: 539 s Aufnahme in zwei
    /// Segmenten, davon rund ein Viertel als Sprache erkannt.
    Future<void> seed({required int speechPerSegmentMs}) async {
      await DriftProjectRepository(db).create(Project(
        id: const ProjectId('p1'),
        name: 'Vorlesung',
        createdAt: DateTime(2026),
        storagePath: tmp.path,
      ));
      await DriftRecordingRepository(db).upsert(Recording(
        id: _recording,
        projectId: const ProjectId('p1'),
        title: 'Dokumentation',
        startedAt: DateTime(2026),
      ));
      final segments = DriftSegmentRepository(db);
      final transcripts = DriftTranscriptRepository(db);
      await segments.upsert(_segment('s1', fromMs: 0, toMs: 300000));
      await segments.upsert(_segment('s2', fromMs: 300000, toMs: 539000));
      await transcripts.upsertSentences([
        _sentence('s1', 0, startMs: 0, lengthMs: speechPerSegmentMs),
        _sentence('s2', 0,
            startMs: 300000, lengthMs: speechPerSegmentMs, uncertain: true),
      ]);
    }

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      tmp = Directory.systemTemp.createTempSync('echonote_diag_');
      db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
      container = ProviderContainer(overrides: [
        configProvider.overrideWithValue(EchoNoteConfig(
          storageDir: tmp.path,
          whisperBinary: '',
          whisperModel: '',
          vadModel: '',
          llamaBinary: '',
          llmModel: '',
        )),
        databaseProvider.overrideWithValue(db),
      ]);
    });

    tearDown(() async {
      container.dispose();
      await db.close();
      tmp.deleteSync(recursive: true);
    });

    Future<void> pumpPanel(WidgetTester tester) async {
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: DiagnosticsPanel(recordingId: _recording)),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('nennt Aufnahmelänge, erkannte Sprache und den Anteil',
        (tester) async {
      await seed(speechPerSegmentMs: 60000); // 120 s von 539 s ≈ 22 %
      await pumpPanel(tester);

      expect(find.byKey(const Key('diagnostics-panel')), findsOneWidget);
      expect(find.text('00:08:59'), findsOneWidget,
          reason: 'die Aufnahmelänge, wie sie hineinging');
      expect(find.textContaining('00:02:00 (22 %)'), findsOneWidget,
          reason: 'ohne diese Zahl bleibt „warum ist da so wenig Text?" '
              'unbeantwortbar');
      expect(find.text('whisper-large-v3-turbo'), findsOneWidget);
    });

    testWidgets('warnt, wenn fast nichts als Sprache ankam — und sagt, was das '
        'nicht heißt', (tester) async {
      await seed(speechPerSegmentMs: 20000); // 40 s von 539 s ≈ 7 %
      await pumpPanel(tester);

      expect(find.byKey(const Key('diagnostics-vad-warning')), findsOneWidget);
      // Der Hinweis darf nicht zum blinden Lockern einladen: Die Schwelle
      // existiert gegen Phantomtext auf Stille (M3).
      expect(find.textContaining('Text auf Stille'), findsOneWidget);
    });

    testWidgets('keine Warnung bei normaler Sprachdichte', (tester) async {
      await seed(speechPerSegmentMs: 240000); // 480 s von 539 s ≈ 89 %
      await pumpPanel(tester);

      expect(find.byKey(const Key('diagnostics-vad-warning')), findsNothing);
    });

    testWidgets('das Panel ist aus dem Transkript heraus erreichbar',
        (tester) async {
      await seed(speechPerSegmentMs: 60000);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: TranscriptPage(recordingId: _recording)),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('toggle-diagnostics')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('diagnostics-panel')), findsOneWidget);
      expect(find.text('Diagnose'), findsOneWidget);
    });
  });
}
