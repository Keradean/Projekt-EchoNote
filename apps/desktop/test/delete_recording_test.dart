/// Eine einzelne Aufnahme löschen (5.2) — die zerstörende Aktion.
///
/// Geprüft wird nicht, dass eine Zeile aus der Liste verschwindet, sondern dass
/// **nichts verwaist**: Segmente, Sätze, Zusammenfassung samt Belegkette und
/// beide Suchindizes. Das ist genau die Klasse von Fehlern, gegen die M5.5
/// gebaut wurde — nur eine Ebene tiefer als das Projekt-Löschen.
///
/// Und die Gegenprobe, ohne die der Test nichts wert wäre: Eine **zweite**
/// Aufnahme im selben Projekt muss vollständig unberührt bleiben. Ein zu weit
/// greifendes `DELETE` sähe sonst genauso erfolgreich aus.
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/projects_page.dart';
import 'package:echonote/transcription_run.dart';
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftSummaryRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Whisper-Ersatz mit Handbremse — hält an, bis der Test freigibt.
final class _GatedEngine implements TranscriptionEngine {
  final _gates = <String, Completer<void>>{};
  final seen = <String>[];
  bool _open = false;

  void openAll() {
    _open = true;
    for (final g in _gates.values) {
      if (!g.isCompleted) g.complete();
    }
  }

  @override
  Stream<TranscriptSentence> transcribe(TranscribeRequest req) async* {
    seen.add(req.segmentId!.value);
    if (!_open) {
      await _gates.putIfAbsent(req.segmentId!.value, Completer<void>.new).future;
    }
    yield TranscriptSentence(
      id: SentenceId('${req.segmentId!.value}_neu'),
      recordingId: req.recordingId!,
      segmentId: req.segmentId!,
      text: 'Frisch transkribiert.',
      startMs: req.segmentStartMs,
      endMs: req.segmentStartMs + 2000,
      confidence: 0.9,
      audioRef: AudioRef(segmentId: req.segmentId!, offsetMs: 0),
    );
  }
}

const _weg = RecordingId('rec-weg');
const _bleibt = RecordingId('rec-bleibt');
const _project = ProjectId('p1');

void main() {
  late Directory tmp;
  late EchoNoteDatabase db;
  late ProviderContainer container;

  Future<int> countIn(String table) async =>
      (await db.customSelect('SELECT count(*) AS c FROM $table').getSingle())
          .read<int>('c');

  /// Legt eine vollständige Aufnahme an: Segment mit Datei, Satz, und auf
  /// Wunsch eine Zusammenfassung mit Belegkette.
  Future<String> seedRecording(
    RecordingId id, {
    required String text,
    bool withSummary = false,
  }) async {
    final dir = Directory('${tmp.path}/audio/${id.value}')
      ..createSync(recursive: true);
    final audioPath = '${dir.path}/part_0001.opus';
    File(audioPath).writeAsBytesSync(List<int>.filled(2048, 7));

    await DriftRecordingRepository(db).upsert(Recording(
      id: id,
      projectId: _project,
      title: 'Aufnahme ${id.value}',
      startedAt: DateTime(2026, 7, 30),
      endedAt: DateTime(2026, 7, 30, 0, 5),
      durationMs: 300000,
      status: RecordingStatus.done,
    ));
    await DriftSegmentRepository(db).upsert(Segment(
      id: SegmentId('${id.value}-s1'),
      recordingId: id,
      index: 1,
      filePath: audioPath,
      startMs: 0,
      endMs: 300000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));
    final satz = TranscriptSentence(
      id: SentenceId('${id.value}-x1'),
      recordingId: id,
      segmentId: SegmentId('${id.value}-s1'),
      text: text,
      startMs: 1000,
      endMs: 4000,
      confidence: 0.94,
      audioRef: AudioRef(segmentId: SegmentId('${id.value}-s1'), offsetMs: 1000),
      model: 'whisper-large-v3-turbo',
    );
    await DriftTranscriptRepository(db).upsertSentences([satz]);

    if (withSummary) {
      await DriftSummaryRepository(db).upsert(Summary(
        id: SummaryId('${id.value}-sum'),
        recordingId: id,
        createdAt: DateTime(2026, 7, 30, 1),
        model: 'qwen2.5-7b-instruct-q4',
        result: GroundingResult(
          accepted: [
            GroundedClaim(text: text, sources: [satz], isUncertain: false),
          ],
          rejected: const [
            RejectedClaim(
              text: 'Die Klausur findet am 22. Mai statt.',
              reason: RejectionReason.unsupportedFact,
              offendingToken: '22',
            ),
          ],
          summaryRejected: false,
        ),
        gaps: const [
          UnprocessedSection(
            firstSentenceNumber: 41,
            lastSentenceNumber: 84,
            reason: 'Ausgabe abgeschnitten',
          ),
        ],
      ));
    }
    return audioPath;
  }

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_del_');
    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
    await DriftProjectRepository(db).create(Project(
      id: _project,
      name: 'Vorlesung',
      createdAt: DateTime(2026),
      storagePath: tmp.path,
    ));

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

  group('Datenseite', () {
    test('LÖSCHT die ganze Kette — und lässt die andere Aufnahme in Ruhe',
        () async {
      final wegAudio =
          await seedRecording(_weg, text: 'Zeitquantum verlangt Präzision.',
              withSummary: true);
      final bleibtAudio = await seedRecording(_bleibt,
          text: 'Halbleiterphysik braucht Geduld.', withSummary: true);

      expect(await countIn('sentences_fts'), 2);
      expect(await countIn('sentences_trigram'), 2);
      expect(await countIn('summary_claim_sources'), 2);

      final report = (await container
              .read(recordingEraserProvider)
              .erase(_weg))
          .valueOrNull!;

      expect(report.complete, isTrue);
      expect(report.segments, 1);
      expect(report.sentences, 1);
      expect(report.summaries, 1);
      expect(report.audioFilesDeleted, 1);

      // --- nichts verwaist ---
      for (final t in const [
        'recordings',
        'segments',
        'sentences',
        'summaries',
        'summary_claims',
        'summary_claim_sources',
        'summary_rejections',
        'summary_gaps',
        'sentences_fts',
        'sentences_trigram',
      ]) {
        expect(await countIn(t), 1,
            reason: '$t: die gelöschte Aufnahme muss raus, die andere bleiben');
      }

      // --- die Suche findet die gelöschte Aufnahme nicht mehr ---
      final transcripts = DriftTranscriptRepository(db);
      expect((await transcripts.search('Zeitquantum')).valueOrNull, isEmpty,
          reason: 'ohne den FTS-Trigger bliebe der Satz durchsuchbar');
      expect((await transcripts.search('Halbleiter')).valueOrNull, hasLength(1),
          reason: 'die andere Aufnahme ist weiterhin auffindbar');

      // --- Dateien und Ordner ---
      expect(File(wegAudio).existsSync(), isFalse);
      expect(Directory('${tmp.path}/audio/${_weg.value}').existsSync(), isFalse,
          reason: 'bliebe der Ordner stehen, durchsuchte ihn die '
              'Wiederherstellung beim nächsten Start');
      expect(File(bleibtAudio).existsSync(), isTrue);
    });

    test('Vorschau nennt die Zahlen, die im Dialog stehen', () async {
      await seedRecording(_weg, text: 'Ein Satz.', withSummary: true);
      final p = (await container.read(recordingEraserProvider).preview(_weg))
          .valueOrNull!;

      expect(p.title, 'Aufnahme rec-weg');
      expect(p.segments, 1);
      expect(p.sentences, 1);
      expect(p.hasSummary, isTrue);
      expect(p.audioFiles, 1);
      expect(p.audioBytes, 2048);
    });

    test('unbekannte Aufnahme scheitert verständlich', () async {
      final r = await container
          .read(recordingEraserProvider)
          .preview(const RecordingId('gibt-es-nicht'));
      expect(r.isErr, isTrue);
      expect(r.fold((_) => '', (e) => e.userMessage), contains('nicht (mehr)'));
    });

    test('eine nicht löschbare Datei wird gemeldet, nicht verschwiegen',
        () async {
      await seedRecording(_weg, text: 'Ein Satz.');
      // Echter Fehlerfall statt Attrappe: schreibgeschützter Ordner.
      final dir = '${tmp.path}/audio/${_weg.value}';
      await Process.run('chmod', ['500', dir]);
      addTearDown(() => Process.run('chmod', ['700', dir]));

      final report =
          (await container.read(recordingEraserProvider).erase(_weg)).valueOrNull!;

      expect(report.complete, isFalse,
          reason: 'ein stiller Teilerfolg verspräche mehr, als geschehen ist');
      expect(report.audioFilesFailed, isNotEmpty);
      // Die Datenbank ist trotzdem sauber — der Rest ist sichtbar und behebbar.
      expect(await countIn('sentences'), 0);
    });
  });

  group('Löschen WÄHREND ein Transkriptionslauf sie verarbeitet', () {
    // Die einzige neue Naht gegenüber dem Projekt-Löschen. `drain()` liest die
    // offenen Segmente einmal zu Beginn und arbeitet danach auf dieser Liste —
    // ein mittendrin gelöschtes Segment ist dort noch enthalten.
    //
    // Muss in **echter** Zeit laufen: Sobald eine Testdatei ein `testWidgets`
    // enthält, steht die Uhr für alle Blöcke darin still — hier wird aber auf
    // tatsächliche Nebenläufigkeit gewartet, nicht auf gepumpte Bilder.
    testWidgets('der Lauf läuft zu Ende, und NICHTS kommt zurück',
        (tester) async {
      await tester.runAsync(() async {
        await seedRecording(_weg, text: 'Wird gelöscht.');
        await seedRecording(_bleibt, text: 'Bleibt.');
        // Beide Segmente wieder offen — der Lauf soll sie anfassen.
        for (final id in const [_weg, _bleibt]) {
          final seg = (await DriftSegmentRepository(db).byRecording(id))
              .valueOrNull!
              .single;
          await DriftSegmentRepository(db).upsert(
            seg.copyWith(transcriptionStatus: TranscriptionStatus.pending),
          );
        }

        final engine = _GatedEngine();
        final live = ProviderContainer(overrides: [
          configProvider.overrideWithValue(EchoNoteConfig(
            storageDir: tmp.path,
            whisperBinary: '',
            whisperModel: '',
            vadModel: '',
            llamaBinary: '',
            llmModel: '',
          )),
          databaseProvider.overrideWithValue(db),
          transcriptionEngineProvider.overrideWithValue(engine),
        ]);
        addTearDown(live.dispose);

        final run = live.read(transcriptionRunProvider.notifier).start();
        // Warten, bis das erste Segment wirklich in Arbeit ist.
        while (engine.seen.isEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }

        // Jetzt löschen — mitten im Lauf.
        final report =
            (await live.read(recordingEraserProvider).erase(_weg)).valueOrNull!;
        expect(report.complete, isTrue);

        engine.openAll();
        await run;

        // 1. Der Lauf ist ordentlich zu Ende gekommen, nicht abgestürzt.
        expect(
            live.read(transcriptionRunProvider), isA<TranscriptionFinished>());

        // 2. **Keine Wiederauferstehung.** Die Queue schreibt Segmentzustände
        //    und Sätze zurück; ohne `PRAGMA foreign_keys = ON` legte dieses
        //    `insertOnConflictUpdate` die gelöschte Zeile wieder an — als Waise
        //    ohne Aufnahme, unsichtbar in der Oberfläche und unauffindbar für
        //    jedes spätere Löschen.
        final zurueck = await db
            .customSelect("SELECT count(*) AS c FROM segments "
                "WHERE recording_id = '${_weg.value}'")
            .getSingle();
        expect(zurueck.read<int>('c'), 0,
            reason: 'ein gelöschtes Segment darf nicht durch den laufenden '
                'Transkriptionslauf zurückkehren');
        expect(await countIn('recordings'), 1);
        expect(await countIn('sentences_fts'), 1);

        // 3. Die andere Aufnahme wurde trotzdem fertig transkribiert.
        final andere = (await DriftSegmentRepository(db).byRecording(_bleibt))
            .valueOrNull!
            .single;
        expect(andere.transcriptionStatus, TranscriptionStatus.transcribed,
            reason: 'ein gelöschter Nachbar darf den Lauf nicht anhalten');
      });
    });
  });

  group('Oberfläche', () {
    Future<void> pumpApp(WidgetTester tester) async {
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProjectsPage()),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('project-p1')));
      await tester.pumpAndSettle();
    }

    testWidgets('die Bestätigung nennt Zahlen und sagt, was NICHT passiert',
        (tester) async {
      await seedRecording(_weg, text: 'Ein Satz.', withSummary: true);
      await seedRecording(_bleibt, text: 'Anderer Satz.');
      await pumpApp(tester);

      await tester.tap(find.byKey(Key('recording-menu-${_weg.value}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aufnahme löschen …'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('delete-recording-confirm')), findsOneWidget);
      expect(find.textContaining('1 Segment, 1 Transkriptsätze'), findsOneWidget);
      expect(find.textContaining('die Zusammenfassung samt Belegen'),
          findsOneWidget);
      expect(find.textContaining('IM PROGRAMM'), findsOneWidget);
      expect(find.textContaining('Andere Aufnahmen des Projekts bleiben unberührt'),
          findsOneWidget);
      // Ohne laufende Transkription steht der Zusatzhinweis nicht da.
      expect(find.byKey(const Key('delete-recording-running-hint')), findsNothing);

      await tester.tap(find.byKey(const Key('delete-recording-confirm-yes')));
      await tester.pumpAndSettle();

      expect(find.byKey(Key('recording-${_weg.value}')), findsNothing);
      expect(find.byKey(Key('recording-${_bleibt.value}')), findsOneWidget);
    });

    testWidgets('Abbrechen löscht nichts', (tester) async {
      await seedRecording(_weg, text: 'Ein Satz.');
      await pumpApp(tester);

      await tester.tap(find.byKey(Key('recording-menu-${_weg.value}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aufnahme löschen …'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();

      expect(find.byKey(Key('recording-${_weg.value}')), findsOneWidget);
      expect(await countIn('recordings'), 1);
    });
  });
}
