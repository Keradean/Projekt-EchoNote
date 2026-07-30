/// M7-ABNAHME an der **echten App**: exportieren und löschen per Klick.
///
/// Der Unit-Test beweist, dass der Renderer die Vorbehalte mitschreibt. Hier
/// geht es um die Kette dahinter: Projektübersicht → Menü → echter Exporter →
/// echte Datenbank → Datei auf der Platte. Und danach: Löschen mit
/// Bestätigung, bis die Suche nichts mehr findet.
///
/// Die exportierte Datei wird zusätzlich nach `ECHONOTE_EXPORT_COPY` kopiert,
/// damit sie ein Mensch ansehen kann — ein Export, den niemand gelesen hat,
/// ist nicht abgenommen.
///
/// Aufruf: `flutter test integration_test/export_erase_test.dart -d linux`
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/projects_page.dart';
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
import 'package:integration_test/integration_test.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late String audioPath;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_m7ui_');
    final audioDir = Directory('${tmp.path}/audio')..createSync(recursive: true);
    audioPath = '${audioDir.path}/part_0001.opus';

    final ff = await Process.run('ffmpeg', [
      '-hide_banner', '-loglevel', 'error', '-y',
      '-ss', '60', '-t', '8', '-i', '$_cache/audio/slice_10min.wav',
      '-ar', '16000', '-ac', '1', '-c:a', 'libopus', '-b:a', '24k', audioPath,
    ]);
    expect(ff.exitCode, 0);

    // Echte Datei-Datenbank — dieselbe, die die App gleich öffnet.
    final db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p1'),
      name: 'Mittelalterliche Philosophie',
      createdAt: DateTime(2026, 4),
      storagePath: tmp.path,
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: const RecordingId('r1'),
      projectId: const ProjectId('p1'),
      title: 'Sitzung 3 — Meister Eckart',
      startedAt: DateTime(2026, 4, 15, 10),
    ));
    await DriftSegmentRepository(db).upsert(Segment(
      id: const SegmentId('s1'),
      recordingId: const RecordingId('r1'),
      index: 1,
      filePath: audioPath,
      startMs: 0,
      endMs: 8000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));

    const belegt = TranscriptSentence(
      id: SentenceId('x1'),
      recordingId: RecordingId('r1'),
      segmentId: SegmentId('s1'),
      text: 'Meister Eckart wird als spätantik eingeordnet.',
      startMs: 1500,
      endMs: 5000,
      confidence: 0.93,
      audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 1500),
      model: 'whisper-large-v3-turbo',
    );
    const unsicher = TranscriptSentence(
      id: SentenceId('x2'),
      recordingId: RecordingId('r1'),
      segmentId: SegmentId('s1'),
      text: 'Er hat spätantike Erasmus',
      startMs: 6000,
      endMs: 7500,
      confidence: 0.22,
      audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 6000),
      isUncertain: true,
      model: 'whisper-large-v3-turbo',
    );
    await DriftTranscriptRepository(db).upsertSentences([belegt, unsicher]);

    await DriftSummaryRepository(db).upsert(Summary(
      id: const SummaryId('sum1'),
      recordingId: const RecordingId('r1'),
      createdAt: DateTime(2026, 4, 15, 11),
      model: 'qwen2.5-7b-instruct-q4',
      result: const GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Meister Eckart wird als spätantik eingeordnet.',
            sources: [belegt],
            isUncertain: false,
          ),
        ],
        rejected: [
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
          reason: 'Ausgabe abgeschnitten — Rest des Abschnitts fehlt',
        ),
      ],
    ));
    await db.close();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  Future<ProviderContainer> pumpApp(WidgetTester tester) async {
    final container = ProviderContainer(overrides: [
      configProvider.overrideWithValue(EchoNoteConfig(
        storageDir: tmp.path,
        whisperBinary: '$_cache/whisper.cpp/build/bin/whisper-cli',
        whisperModel: '$_cache/models/ggml-large-v3-turbo.bin',
        vadModel: '$_cache/models/ggml-silero-v5.1.2.bin',
        llamaBinary: '$_cache/llama.cpp/build/bin/llama-cli',
        llmModel: '$_cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf',
      )),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: ProjectsPage()),
    ));
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> chooseMenu(WidgetTester tester, String entry) async {
    await tester.tap(find.byKey(const Key('project-menu-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(entry));
    await tester.pumpAndSettle();
  }

  testWidgets('REAL: Klick auf „Als Markdown exportieren" schreibt eine Datei, '
      'die die Belege trägt', (tester) async {
    await pumpApp(tester);
    expect(find.text('Mittelalterliche Philosophie'), findsOneWidget);

    await chooseMenu(tester, 'Als Markdown exportieren');

    final dir = Directory('${tmp.path}/export');
    expect(dir.existsSync(), isTrue, reason: 'Exportordner muss entstehen');
    final files = dir.listSync().whereType<File>().toList();
    expect(files, hasLength(1));

    final md = files.single.readAsStringSync();
    expect(md, contains(GroundingDisclosure.text));
    expect(md, contains('Beleg 00:00:01 — „Meister Eckart wird als spätantik'));
    expect(md, contains('[Unklare Passage 00:00:06]'));
    expect(md, contains('Unvollständig'));
    expect(md, contains('Angabe „22" kommt in den Quellsätzen nicht vor'));

    // Zum Ansehen aus dem Temp-Ordner herausretten.
    final copyTo = Platform.environment['ECHONOTE_EXPORT_COPY'];
    if (copyTo != null) {
      File('$copyTo/${files.single.uri.pathSegments.last}')
          .writeAsStringSync(md);
    }
    // ignore: avoid_print
    print('EXPORTIERT: ${files.single.path} (${md.length} Zeichen)');
  });

  testWidgets('REAL: Löschen fragt nach, räumt ab und lässt den Export liegen',
      (tester) async {
    await pumpApp(tester);

    // Erst exportieren — die Datei soll das Löschen überleben.
    await chooseMenu(tester, 'Als Markdown exportieren');
    final exportFile =
        Directory('${tmp.path}/export').listSync().whereType<File>().single;

    await chooseMenu(tester, 'Projekt löschen …');
    expect(find.byKey(const Key('delete-confirm')), findsOneWidget);
    // Auf den Satz im Dialog prüfen, nicht auf „1 Aufnahme" allein — das steht
    // auch in der Projektzeile darunter.
    expect(find.textContaining('Entfernt wird: 1 Aufnahme, 2 Transkriptsätze'),
        findsOneWidget);
    expect(find.textContaining('IM PROGRAMM'), findsOneWidget);

    await tester.tap(find.byKey(const Key('delete-confirm-yes')));
    // Echtes Löschen fasst Datenbank UND Dateien an — das ist nicht in einem
    // Frame erledigt, anders als beim Fake im Widget-Test.
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.textContaining('Gelöscht:').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    expect(find.textContaining('Gelöscht:'), findsOneWidget);
    expect(find.text('Mittelalterliche Philosophie'), findsNothing,
        reason: 'die Liste muss sich nach dem Löschen aktualisieren');

    // Gegen die echte Datei-Datenbank nachsehen — nicht gegen die Oberfläche.
    final db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
    addTearDown(db.close);
    for (final t in const [
      'projects',
      'recordings',
      'sentences',
      'summaries',
      'summary_claims',
      'sentences_fts',
      'sentences_trigram',
    ]) {
      final c = (await db.customSelect('SELECT count(*) AS c FROM $t')
              .getSingle())
          .read<int>('c');
      expect(c, 0, reason: '$t muss nach dem Löschen leer sein');
    }
    final hits = await DriftTranscriptRepository(db).search('Eckart');
    expect(hits.valueOrNull, isEmpty);

    expect(File(audioPath).existsSync(), isFalse, reason: 'Audio ist weg');
    expect(exportFile.existsSync(), isTrue,
        reason: 'der Export gehört dem Nutzer und bleibt — genau das sagt die '
            'Bestätigung zu');
  });
}
