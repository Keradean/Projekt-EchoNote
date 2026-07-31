/// ABNAHME an der **echten App**: eine Aufnahme löschen (5.2).
///
/// Zwei Aufnahmen im selben Projekt, beide vollständig — Segment mit echter
/// Opus-Datei, Transkript, Zusammenfassung samt Belegkette. Gelöscht wird
/// **eine**, per Klick durch das Kontextmenü und die Bestätigung. Geprüft wird
/// danach an der echten Datenbank und der echten Platte, dass die eine restlos
/// weg ist und die andere vollständig unberührt.
///
/// Aufruf: `flutter test integration_test/delete_recording_test.dart -d linux`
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
const _weg = RecordingId('rec-weg');
const _bleibt = RecordingId('rec-bleibt');
const _project = ProjectId('p1');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late EchoNoteDatabase db;
  final audio = <String, String>{};

  Future<int> countIn(String table) async =>
      (await db.customSelect('SELECT count(*) AS c FROM $table').getSingle())
          .read<int>('c');

  Future<void> seed(RecordingId id, {required String text, required String ss}) async {
    final dir = Directory('${tmp.path}/audio/${id.value}')
      ..createSync(recursive: true);
    final path = '${dir.path}/part_0001.opus';
    final ff = await Process.run('ffmpeg', [
      '-hide_banner', '-loglevel', 'error', '-y',
      '-ss', ss, '-t', '8', '-i', '$_cache/audio/slice_10min.wav',
      '-ar', '16000', '-ac', '1', '-c:a', 'libopus', '-b:a', '24k', path,
    ]);
    expect(ff.exitCode, 0, reason: 'Testaudio nicht erzeugbar');
    audio[id.value] = path;

    await DriftRecordingRepository(db).upsert(Recording(
      id: id,
      projectId: _project,
      title: 'Aufnahme ${id.value}',
      startedAt: DateTime(2026, 7, 30),
      endedAt: DateTime(2026, 7, 30, 0, 5),
      durationMs: 8000,
      status: RecordingStatus.done,
    ));
    await DriftSegmentRepository(db).upsert(Segment(
      id: SegmentId('${id.value}-s1'),
      recordingId: id,
      index: 1,
      filePath: path,
      startMs: 0,
      endMs: 8000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));
    final satz = TranscriptSentence(
      id: SentenceId('${id.value}-x1'),
      recordingId: id,
      segmentId: SegmentId('${id.value}-s1'),
      text: text,
      startMs: 1500,
      endMs: 5000,
      confidence: 0.94,
      audioRef: AudioRef(segmentId: SegmentId('${id.value}-s1'), offsetMs: 1500),
      model: 'whisper-large-v3-turbo',
    );
    await DriftTranscriptRepository(db).upsertSentences([satz]);
    await DriftSummaryRepository(db).upsert(Summary(
      id: SummaryId('${id.value}-sum'),
      recordingId: id,
      createdAt: DateTime(2026, 7, 30, 1),
      model: 'qwen2.5-7b-instruct-q4',
      result: GroundingResult(
        accepted: [GroundedClaim(text: text, sources: [satz], isUncertain: false)],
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

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_delui_');
    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
    await DriftProjectRepository(db).create(Project(
      id: _project,
      name: 'Vorlesung',
      createdAt: DateTime(2026),
      storagePath: tmp.path,
    ));
    await seed(_weg, text: 'Das Zeitquantum verlangt Präzision.', ss: '60');
    await seed(_bleibt, text: 'Die Halbleiterphysik braucht Geduld.', ss: '120');
  });

  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  testWidgets('REAL: Klick auf „Aufnahme löschen" räumt genau eine Aufnahme ab',
      (tester) async {
    final container = ProviderContainer(overrides: [
      configProvider.overrideWithValue(EchoNoteConfig(
        storageDir: tmp.path,
        whisperBinary: '$_cache/whisper.cpp/build/bin/whisper-cli',
        whisperModel: '$_cache/models/ggml-large-v3-turbo.bin',
        vadModel: '$_cache/models/ggml-silero-v5.1.2.bin',
        llamaBinary: '$_cache/llama.cpp/build/bin/llama-cli',
        llmModel: '$_cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf',
      )),
      databaseProvider.overrideWithValue(db),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: ProjectsPage()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('project-p1')));
    await tester.pumpAndSettle();

    // Vorher: beide da, beide auffindbar.
    expect(await countIn('sentences_fts'), 2);
    expect(await countIn('sentences_trigram'), 2);

    await tester.tap(find.byKey(Key('recording-menu-${_weg.value}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aufnahme löschen …'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('delete-recording-confirm')), findsOneWidget);
    expect(find.textContaining('die Zusammenfassung samt Belegen'), findsOneWidget);

    await tester.tap(find.byKey(const Key('delete-recording-confirm-yes')));
    await tester.pumpAndSettle();

    // --- Datenbank: die eine raus, die andere unangetastet ---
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
      expect(await countIn(t), 1, reason: 'Tabelle $t');
    }

    // --- Suche: die gelöschte ist nicht mehr auffindbar, die andere schon ---
    final transcripts = DriftTranscriptRepository(db);
    expect((await transcripts.search('Zeitquantum')).valueOrNull, isEmpty);
    expect((await transcripts.search('Halbleiter')).valueOrNull, hasLength(1));

    // --- Platte: Datei UND Ordner der gelöschten Aufnahme weg ---
    expect(File(audio[_weg.value]!).existsSync(), isFalse);
    expect(Directory('${tmp.path}/audio/${_weg.value}').existsSync(), isFalse);
    expect(File(audio[_bleibt.value]!).existsSync(), isTrue);
    expect(File(audio[_bleibt.value]!).lengthSync(), greaterThan(0));

    // --- Oberfläche: eine Zeile weg, eine da ---
    expect(find.byKey(Key('recording-${_weg.value}')), findsNothing);
    expect(find.byKey(Key('recording-${_bleibt.value}')), findsOneWidget);

    // ignore: avoid_print
    print('GELÖSCHT: ${_weg.value} restlos (DB, beide Indizes, Datei, Ordner), '
        'unberührt geblieben: ${_bleibt.value} '
        '(${File(audio[_bleibt.value]!).lengthSync()} Bytes)');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
