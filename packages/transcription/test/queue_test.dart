/// M3-ABNAHME: Queue-Verhalten, Schwerpunkt **Wiederaufnahme nach Neustart**.
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:test/test.dart';

/// Engine-Fake mit steuerbarem Verhalten je Aufruf.
final class _ScriptedEngine implements TranscriptionEngine {
  _ScriptedEngine(this.behaviour);

  /// Liefert Sätze oder wirft — abhängig vom Aufrufzähler.
  final List<TranscriptSentence> Function(int call, TranscribeRequest req) behaviour;
  int calls = 0;
  final seenSegments = <String>[];

  @override
  Stream<TranscriptSentence> transcribe(TranscribeRequest req) async* {
    final n = calls++;
    seenSegments.add(req.segmentId?.value ?? '?');
    for (final s in behaviour(n, req)) {
      yield s;
    }
  }
}

TranscriptSentence _sentence(TranscribeRequest req, int i, String text) =>
    TranscriptSentence(
      id: SentenceId('${req.segmentId?.value}_$i'),
      recordingId: req.recordingId ?? const RecordingId('r1'),
      segmentId: req.segmentId ?? const SegmentId('s1'),
      text: text,
      startMs: req.segmentStartMs + i * 1000,
      endMs: req.segmentStartMs + (i + 1) * 1000,
      confidence: 0.9,
      audioRef: AudioRef(
        segmentId: req.segmentId ?? const SegmentId('s1'),
        offsetMs: i * 1000,
      ),
    );

void main() {
  late EchoNoteDatabase db;
  late DriftSegmentRepository segments;
  late DriftTranscriptRepository transcripts;

  Future<void> seed({int segmentCount = 1}) async {
    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p1'),
      name: 'P',
      createdAt: DateTime(2026),
      storagePath: '/tmp',
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: const RecordingId('r1'),
      projectId: const ProjectId('p1'),
      title: 'R',
      startedAt: DateTime(2026),
    ));
    for (var i = 1; i <= segmentCount; i++) {
      await segments.upsert(Segment(
        id: SegmentId('s$i'),
        recordingId: const RecordingId('r1'),
        index: i,
        filePath: '/tmp/part_000$i.opus',
        startMs: (i - 1) * 300000,
        endMs: i * 300000,
        finalized: true,
      ));
    }
  }

  setUp(() async {
    db = EchoNoteDatabase.memory();
    segments = DriftSegmentRepository(db);
    transcripts = DriftTranscriptRepository(db);
  });
  tearDown(() => db.close());

  // Bewusst keine feste Versionsnummer: der Queue-Test interessiert sich nur
  // dafür, dass der Versuchszähler aus M3 persistiert wird — nicht dafür, in
  // welcher Schemaversion das gerade steht.
  test('Versuchszähler ist persistiert (Schema ausreichend für M3)', () async {
    expect(db.schemaVersion, greaterThanOrEqualTo(2));
    final rows = await db
        .customSelect("SELECT count(*) AS c FROM pragma_table_info('segments') "
            "WHERE name = 'transcription_attempts'")
        .getSingle();
    expect(rows.read<int>('c'), 1);
  });

  test('verarbeitet offene Segmente und schreibt Sätze mit Zeitachse', () async {
    await seed(segmentCount: 2);
    final engine = _ScriptedEngine((call, req) => [
          _sentence(req, 0, 'Satz A'),
          _sentence(req, 1, 'Satz B'),
        ]);

    final r = await TranscriptionQueue(
      engine: engine,
      segments: segments,
      transcripts: transcripts,
    ).drain();

    expect(r.transcribed, 2);
    expect(engine.seenSegments, ['s1', 's2']);
    final all = (await transcripts.byRecording(const RecordingId('r1'))).valueOrNull!;
    expect(all, hasLength(4));
    // Segment 2 beginnt bei 300000 ms → Zeitachse korrekt fortgeführt
    expect(all.map((s) => s.startMs), containsAll([0, 1000, 300000, 301000]));
    final segs = (await segments.byRecording(const RecordingId('r1'))).valueOrNull!;
    expect(segs.every((s) => s.transcriptionStatus == TranscriptionStatus.transcribed),
        isTrue);
  });

  group('Laufbericht (Grundlage für Anzeige und Diagnose)', () {
    test('nennt ALLE Aufnahmen, die der Lauf angefasst hat — nicht nur eine',
        () async {
      // `drain()` arbeitet global. Wer daraus nur eine Aufnahme auffrischt,
      // lässt die übrigen Transkripte bis zum Neustart unsichtbar.
      await seed(segmentCount: 1);
      await DriftRecordingRepository(db).upsert(Recording(
        id: const RecordingId('r2'),
        projectId: const ProjectId('p1'),
        title: 'Zweite',
        startedAt: DateTime(2026),
      ));
      await segments.upsert(const Segment(
        id: SegmentId('s2'),
        recordingId: RecordingId('r2'),
        index: 1,
        filePath: '/tmp/r2_part_0001.opus',
        startMs: 0,
        endMs: 300000,
        finalized: true,
      ));

      final r = await TranscriptionQueue(
        engine: _ScriptedEngine((call, req) => [_sentence(req, 0, 'X')]),
        segments: segments,
        transcripts: transcripts,
      ).drain();

      expect(r.transcribed, 2);
      expect(r.affectedRecordings.map((id) => id.value).toSet(), {'r1', 'r2'});
    });

    test('misst je Segment, wie viel Audio als Sprache übrig blieb', () async {
      // Der Fall aus dem echten Gebrauch: formal erfolgreich, inhaltlich fast
      // leer. Ohne diese Zahl ist er von "die Aufnahme war eben kurz" nicht zu
      // unterscheiden.
      await seed(segmentCount: 1); // Segment: 0…300 000 ms
      final r = await TranscriptionQueue(
        engine: _ScriptedEngine((call, req) => [
              // zwei Sätze à 1000 ms = 2 s Sprache in 300 s Audio
              _sentence(req, 0, 'Kurz'),
              _sentence(req, 1, 'Auch kurz'),
            ]),
        segments: segments,
        transcripts: transcripts,
      ).drain();

      final d = r.processed.single;
      expect(d.segmentId.value, 's1');
      expect(d.audioMs, 300000);
      expect(d.speechMs, 2000);
      expect(d.sentences, 2);
      expect(d.speechRatio, closeTo(0.0067, 0.0005));
      expect(d.ok, isTrue);
      expect(r.audioMs, 300000);
      expect(r.speechMs, 2000);
    });

    test('ein gescheitertes Segment trägt seinen Fehler mit', () async {
      await seed(segmentCount: 1);
      final r = await TranscriptionQueue(
        engine: _ScriptedEngine((call, req) => throw StateError('decode kaputt')),
        segments: segments,
        transcripts: transcripts,
        baseBackoff: Duration.zero,
        sleep: (_) async {},
      ).drain();

      final d = r.processed.single;
      expect(d.ok, isFalse);
      expect(d.error, contains('decode kaputt'));
      expect(d.speechMs, 0);
      // Auch der Fehlversuch zählt als angefasst: Der Segmentzustand hat sich
      // geändert, die Anzeige muss ihn sehen.
      expect(r.affectedRecordings.single.value, 'r1');
    });
  });

  group('Wiederaufnahme nach Neustart', () {
    test('verwaistes inProgress wird zurückgeholt und genau EINMAL neu verarbeitet',
        () async {
      await seed();
      // Zustand nach einem Absturz mitten in der Transkription:
      await segments.upsert(const Segment(
        id: SegmentId('s1'),
        recordingId: RecordingId('r1'),
        index: 1,
        filePath: '/tmp/part_0001.opus',
        startMs: 0,
        endMs: 300000,
        finalized: true,
        transcriptionStatus: TranscriptionStatus.inProgress,
      ));
      // … samt Teilergebnis, das der abgestürzte Lauf hinterlassen hat.
      await transcripts.upsertSentences([
        TranscriptSentence(
          id: const SentenceId('s1_0'),
          recordingId: const RecordingId('r1'),
          segmentId: const SegmentId('s1'),
          text: 'Teilergebnis vor dem Absturz',
          startMs: 0,
          endMs: 1000,
          confidence: 0.9,
          audioRef: const AudioRef(segmentId: SegmentId('s1'), offsetMs: 0),
        ),
      ]);

      expect((await segments.orphanedInProgress()).valueOrNull, hasLength(1));
      expect((await segments.pending()).valueOrNull, isEmpty,
          reason: 'ohne Reclaim wäre der Job unsichtbar = verloren');

      final engine = _ScriptedEngine((call, req) => [
            _sentence(req, 0, 'Vollständiger Satz A'),
            _sentence(req, 1, 'Vollständiger Satz B'),
          ]);
      final r = await TranscriptionQueue(
        engine: engine,
        segments: segments,
        transcripts: transcripts,
      ).drain();

      // 1) nicht verloren
      expect(r.reclaimed, 1);
      expect(r.transcribed, 1);
      // 2) nicht doppelt
      expect(engine.calls, 1);
      final sentences =
          (await transcripts.bySegment(const SegmentId('s1'))).valueOrNull!;
      expect(sentences, hasLength(2),
          reason: 'Teilergebnis ersetzt, nicht ergänzt');
      expect(sentences.map((s) => s.text),
          everyElement(contains('Vollständiger')));
      expect(sentences.map((s) => s.id.value).toSet(), hasLength(2));
    });

    test('erneuter Lauf ohne verwaiste Jobs verarbeitet nichts doppelt', () async {
      await seed();
      final engine = _ScriptedEngine((call, req) => [_sentence(req, 0, 'X')]);
      final q = TranscriptionQueue(
        engine: engine,
        segments: segments,
        transcripts: transcripts,
      );

      expect((await q.drain()).transcribed, 1);
      final second = await q.drain();
      expect(second.reclaimed, 0);
      expect(second.transcribed, 0, reason: 'bereits transkribiert');
      expect(engine.calls, 1);
    });
  });

  group('Fehlerbehandlung', () {
    test('Retry mit Backoff, danach dead_letter — Zähler überlebt Neustart',
        () async {
      await seed();
      final engine = _ScriptedEngine((call, req) => throw StateError('decode kaputt'));
      final slept = <Duration>[];
      TranscriptionQueue makeQueue() => TranscriptionQueue(
            engine: engine,
            segments: segments,
            transcripts: transcripts,
            maxAttempts: 3,
            baseBackoff: const Duration(milliseconds: 10),
            sleep: (d) async => slept.add(d),
          );

      // Lauf 1 + 2: retrybar, Zähler steigt in der DB
      expect((await makeQueue().drain()).failed, 1);
      expect((await segments.byRecording(const RecordingId('r1')))
          .valueOrNull!.single.transcriptionAttempts, 1);
      expect((await makeQueue().drain()).failed, 1);
      expect((await segments.byRecording(const RecordingId('r1')))
          .valueOrNull!.single.transcriptionAttempts, 2);

      // Lauf 3: Grenze erreicht → dead_letter
      final third = await makeQueue().drain();
      expect(third.deadLettered, 1);
      final seg = (await segments.byRecording(const RecordingId('r1')))
          .valueOrNull!.single;
      expect(seg.transcriptionStatus, TranscriptionStatus.deadLetter);
      expect(seg.transcriptionAttempts, 3);

      // Backoff wächst exponentiell
      expect(slept.map((d) => d.inMilliseconds).toList(), [10, 20]);

      // dead_letter blockiert die Queue nicht mehr
      expect((await makeQueue().drain()).transcribed, 0);
    });

    test('ein defektes Segment blockiert die übrigen nicht', () async {
      await seed(segmentCount: 3);
      final engine = _ScriptedEngine((call, req) {
        if (req.segmentId?.value == 's2') throw StateError('kaputt');
        return [_sentence(req, 0, 'ok')];
      });

      final r = await TranscriptionQueue(
        engine: engine,
        segments: segments,
        transcripts: transcripts,
        baseBackoff: Duration.zero,
        sleep: (_) async {},
      ).drain();

      expect(r.transcribed, 2);
      expect(r.failed, 1);
      expect(engine.seenSegments, ['s1', 's2', 's3']);
    });
  });

  group('Prozess-Kill (echter Absturz)', () {
    test('SIGKILL mitten in der Transkription: Job überlebt als inProgress und '
        'wird beim Neustart genau einmal wiederaufgenommen', () async {
      // Der "Neustart" öffnet bewusst eine zweite DB-Instanz im selben Prozess.
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      addTearDown(
          () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

      final tmp = Directory.systemTemp.createTempSync('echonote_qkill_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final dbPath = '${tmp.path}/echonote.sqlite';

      final proc = await Process.start(
        Platform.resolvedExecutable,
        ['run', 'test/queue_kill_harness.dart', dbPath],
      );
      addTearDown(() => proc.kill(ProcessSignal.sigkill));

      final inProgress = Completer<void>();
      proc.stdout.transform(const SystemEncoding().decoder).listen((s) {
        if (s.contains('IN_PROGRESS') && !inProgress.isCompleted) {
          inProgress.complete();
        }
      });
      unawaited(proc.stderr.drain<void>());
      await inProgress.future.timeout(const Duration(seconds: 90));

      // Harter Abschuss, während der Job läuft.
      proc.kill(ProcessSignal.sigkill);
      await proc.exitCode;

      // --- "Neustart": frische DB-Verbindung auf dieselbe Datei ---
      final db2 = EchoNoteDatabase(NativeDatabase(File(dbPath)));
      addTearDown(db2.close);
      final segs2 = DriftSegmentRepository(db2);
      final tx2 = DriftTranscriptRepository(db2);

      expect((await segs2.orphanedInProgress()).valueOrNull, hasLength(1),
          reason: 'der Absturz hinterlässt den Job als inProgress');

      final engine = _ScriptedEngine((call, req) => [
            _sentence(req, 0, 'Nach Neustart A'),
            _sentence(req, 1, 'Nach Neustart B'),
          ]);
      final r = await TranscriptionQueue(
        engine: engine,
        segments: segs2,
        transcripts: tx2,
      ).drain();

      expect(r.reclaimed, 1, reason: 'nicht verloren');
      expect(engine.calls, 1, reason: 'nicht doppelt');
      final sentences = (await tx2.bySegment(const SegmentId('s1'))).valueOrNull!;
      expect(sentences, hasLength(2));
      expect(sentences.map((s) => s.text),
          everyElement(contains('Nach Neustart')),
          reason: 'Teilergebnis des abgestürzten Laufs wurde ersetzt');
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
