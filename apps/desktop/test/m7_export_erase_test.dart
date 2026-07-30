/// M7-ABNAHME: Export und Löschen am **echten** Bestand.
///
/// Keine Fixtures: echte SQLite-Datei, echte Repositories, echte Opus-Datei auf
/// der Platte, echte geschriebene Exportdateien. Geprüft wird, was der Nutzer
/// am Ende in der Hand hält — die Datei — und was nach dem Löschen wirklich
/// verschwindet. Beides ist an Fixtures nicht zu haben: Ob ein Trigger einen
/// Suchindex leert und ob eine Datei tatsächlich weg ist, zeigt nur der echte
/// Durchlauf.
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftSummaryRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_export/echonote_export.dart';
import 'package:flutter_test/flutter_test.dart';

String get _sourceAudio =>
    '${Platform.environment['HOME']}/echonote-spike-cache/audio/slice_10min.wav';

void main() {
  late Directory tmp;
  late EchoNoteDatabase db;
  late FileExporter exporter;
  late LocalProjectEraser eraser;
  late String audioPath;

  Future<int> countIn(String table) async =>
      (await db.customSelect('SELECT count(*) AS c FROM $table').getSingle())
          .read<int>('c');

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_m7_');
    final audioDir = Directory('${tmp.path}/audio')..createSync(recursive: true);
    audioPath = '${audioDir.path}/part_0001.opus';

    // Echte Audiodatei — beim Löschen soll etwas Wirkliches verschwinden.
    final ff = await Process.run('ffmpeg', [
      '-hide_banner', '-loglevel', 'error', '-y',
      '-ss', '60', '-t', '5', '-i', _sourceAudio,
      '-ar', '16000', '-ac', '1',
      '-c:a', 'libopus', '-b:a', '24k', audioPath,
    ]);
    expect(ff.exitCode, 0, reason: 'Testaudio nicht erzeugbar');

    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
    final projects = DriftProjectRepository(db);
    final recordings = DriftRecordingRepository(db);
    final segments = DriftSegmentRepository(db);
    final transcripts = DriftTranscriptRepository(db);
    final summaries = DriftSummaryRepository(db);

    await projects.create(Project(
      id: const ProjectId('p1'),
      name: 'Mittelalterliche Philosophie',
      createdAt: DateTime(2026, 4, 1),
      storagePath: tmp.path,
    ));
    await recordings.upsert(Recording(
      id: const RecordingId('r1'),
      projectId: const ProjectId('p1'),
      title: 'Sitzung 3',
      startedAt: DateTime(2026, 4, 15, 10),
    ));
    await segments.upsert(Segment(
      id: const SegmentId('s1'),
      recordingId: const RecordingId('r1'),
      index: 1,
      filePath: audioPath,
      startMs: 0,
      endMs: 5000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));

    const belegt = TranscriptSentence(
      id: SentenceId('x1'),
      recordingId: RecordingId('r1'),
      segmentId: SegmentId('s1'),
      text: 'Das Zeitquantum verlangt Präzision.',
      startMs: 1000,
      endMs: 4000,
      confidence: 0.94,
      audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 1000),
      model: 'whisper-large-v3-turbo',
    );
    const unsicher = TranscriptSentence(
      id: SentenceId('x2'),
      recordingId: RecordingId('r1'),
      segmentId: SegmentId('s1'),
      text: 'Er hat spätantike Erasmus',
      startMs: 8000,
      endMs: 10000,
      confidence: 0.22,
      audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 8000),
      isUncertain: true,
      model: 'whisper-large-v3-turbo',
    );
    await transcripts.upsertSentences([belegt, unsicher]);

    await summaries.upsert(Summary(
      id: const SummaryId('sum1'),
      recordingId: const RecordingId('r1'),
      createdAt: DateTime(2026, 4, 15, 11),
      model: 'qwen2.5-7b-instruct-q4',
      result: const GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Das Zeitquantum verlangt Präzision.',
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
          reason: 'Ausgabe abgeschnitten',
        ),
      ],
    ));

    exporter = FileExporter(
      projects: projects,
      recordings: recordings,
      segments: segments,
      transcripts: transcripts,
      summaries: summaries,
      outputDir: '${tmp.path}/export',
    );
    eraser = LocalProjectEraser(
      projects: projects,
      recordings: recordings,
      segments: segments,
      transcripts: transcripts,
      summaries: summaries,
    );
  });

  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  test('REAL: exportierte Markdown-Datei trägt Belege, Marken und Vorbehalte',
      () async {
    final path = (await exporter.exportMarkdown(const ProjectId('p1')))
        .valueOrNull;
    expect(path, isNotNull, reason: 'Export muss eine Datei schreiben');

    final file = File(path!);
    expect(file.existsSync(), isTrue);
    final md = file.readAsStringSync();

    // Genau das, was ohne die App verloren ginge:
    expect(md, contains(GroundingDisclosure.text));
    expect(md, contains('Beleg 00:00:01 — „Das Zeitquantum verlangt Präzision."'),
        reason: 'die Belegkette aus der Datenbank muss im Dokument ankommen');
    expect(md, contains('[Unklare Passage 00:00:08]'));
    expect(md, contains('Unvollständig'));
    expect(md, contains('Sätze 41–84'));
    expect(md, contains('Angabe „22" kommt in den Quellsätzen nicht vor'));
    expect(md, contains('Mittelalterliche Philosophie'));
  });

  test('REAL: JSON-Datei ist verlustfrei wieder lesbar', () async {
    final path =
        (await exporter.exportJson(const ProjectId('p1'))).valueOrNull!;
    final bundle = bundleFromJson(File(path).readAsStringSync());

    final r = bundle.recordings.single;
    expect(r.sentences.map((s) => s.id.value), ['x1', 'x2']);
    expect(r.sentences.last.isUncertain, isTrue);

    final claim = r.summary!.result.accepted.single;
    expect(claim.sources.single.id.value, 'x1');
    expect(claim.sources.single.audioRef.offsetMs, 1000,
        reason: 'ohne audio_ref wäre der Beleg nach dem Export nicht mehr an '
            'die Aufnahme zu binden');
    expect(r.summary!.isIncomplete, isTrue);
    expect(r.summary!.result.rejected.single.offendingToken, '22');
  });

  test('REAL: Löschen leert Datenbank UND Suchindizes und entfernt das Audio',
      () async {
    // Erst exportieren — die Datei muss das Löschen überleben.
    final exportPath =
        (await exporter.exportMarkdown(const ProjectId('p1'))).valueOrNull!;

    final preview = (await eraser.preview(const ProjectId('p1'))).valueOrNull!;
    expect(preview.recordings, 1);
    expect(preview.sentences, 2);
    expect(preview.summaries, 1);
    expect(preview.audioFiles, 1);
    expect(preview.audioBytes, greaterThan(0),
        reason: 'die Bestätigung nennt Zahlen — sie müssen stimmen');

    final report = (await eraser.erase(const ProjectId('p1'))).valueOrNull!;
    expect(report.complete, isTrue);
    expect(report.audioFilesDeleted, 1);

    // Datenbank: alle Kindtabellen leer …
    for (final t in const [
      'projects',
      'recordings',
      'segments',
      'sentences',
      'summaries',
      'summary_claims',
      'summary_claim_sources',
      'summary_rejections',
      'summary_gaps',
    ]) {
      expect(await countIn(t), 0, reason: '$t muss leer sein');
    }
    // … und beide Suchindizes ebenso (das leisten die Trigger aus M5.5).
    expect(await countIn('sentences_fts'), 0);
    expect(await countIn('sentences_trigram'), 0);
    final hits = await DriftTranscriptRepository(db).search('Zeitquantum');
    expect(hits.valueOrNull, isEmpty, reason: 'nichts bleibt auffindbar');

    // Die Audiodatei ist wirklich weg …
    expect(File(audioPath).existsSync(), isFalse);
    // … die exportierte Datei aber nicht. Genau das sagt die Bestätigung zu:
    // „im Programm gelöscht", nicht „überall".
    expect(File(exportPath).existsSync(), isTrue,
        reason: 'ein Export gehört dem Nutzer und wird nicht mitgelöscht');
  });

  test('REAL: schlägt das Löschen einer Audiodatei fehl, wird das gemeldet',
      () async {
    // Echter Fehlerfall statt Attrappe: Im schreibgeschützten Ordner lässt sich
    // die Datei nicht entfernen — genau das kann auf fremden Datenträgern oder
    // nach einem Rechtewechsel passieren.
    final audioDir = File(audioPath).parent.path;
    await Process.run('chmod', ['500', audioDir]);
    addTearDown(() => Process.run('chmod', ['700', audioDir]));

    final report = (await eraser.erase(const ProjectId('p1'))).valueOrNull!;
    expect(report.complete, isFalse,
        reason: 'ein stiller Teilerfolg verspräche mehr, als geschehen ist');
    expect(report.audioFilesFailed, hasLength(1));
    // Die Datenbank ist trotzdem sauber — der Rest ist sichtbar und behebbar.
    expect(await countIn('sentences'), 0);
  });

  test('Export eines unbekannten Projekts scheitert verständlich', () async {
    final r = await exporter.exportMarkdown(const ProjectId('gibt-es-nicht'));
    expect(r.isErr, isTrue);
    expect(r.fold((_) => '', (e) => e.userMessage), contains('nicht (mehr)'));
  });
}
