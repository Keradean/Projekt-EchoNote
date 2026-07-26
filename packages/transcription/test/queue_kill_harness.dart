/// Kill-Test-Opfer für die Queue (M3-Abnahme): startet die Transkription eines
/// Segments und bleibt darin hängen, bis es hart abgeschossen wird. Der Job steht
/// dann dauerhaft als `inProgress` in der DB — genau der Zustand, den ein Absturz
/// mitten in der Verarbeitung hinterlässt.
///
/// Aufruf: `dart test/queue_kill_harness.dart DBPFAD`
library;

import 'dart:io';

import 'package:drift/native.dart';
// Nur die DB-API zeigen — die Drift-Row-Klassen (Project/Recording/Segment)
// kollidieren sonst mit den gleichnamigen Domain-Entitäten.
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_transcription/echonote_transcription.dart';

/// Engine, die zu transkribieren beginnt und dann nie fertig wird.
final class _HangingEngine implements TranscriptionEngine {
  const _HangingEngine();

  @override
  Stream<TranscriptSentence> transcribe(TranscribeRequest req) async* {
    // Ein Teilergebnis wird bereits geliefert …
    yield TranscriptSentence(
      id: SentenceId('${req.segmentId?.value}_0'),
      recordingId: req.recordingId ?? const RecordingId('r1'),
      segmentId: req.segmentId ?? const SegmentId('s1'),
      text: 'Teilergebnis vor dem Absturz',
      startMs: req.segmentStartMs,
      endMs: req.segmentStartMs + 1000,
      confidence: 0.9,
      audioRef: AudioRef(
        segmentId: req.segmentId ?? const SegmentId('s1'),
        offsetMs: 0,
      ),
    );
    stdout.writeln('IN_PROGRESS');
    await stdout.flush();
    // … dann stirbt der Prozess hier (SIGKILL von außen).
    await Future<void>.delayed(const Duration(minutes: 10));
  }
}

Future<void> main(List<String> args) async {
  final db = EchoNoteDatabase(NativeDatabase(File(args[0])));
  final projects = DriftProjectRepository(db);
  final recordings = DriftRecordingRepository(db);
  final segments = DriftSegmentRepository(db);
  final transcripts = DriftTranscriptRepository(db);

  await projects.create(Project(
    id: const ProjectId('p1'),
    name: 'Kill',
    createdAt: DateTime(2026),
    storagePath: '/tmp',
  ));
  await recordings.upsert(Recording(
    id: const RecordingId('r1'),
    projectId: const ProjectId('p1'),
    title: 'Kill',
    startedAt: DateTime(2026),
  ));
  await segments.upsert(const Segment(
    id: SegmentId('s1'),
    recordingId: RecordingId('r1'),
    index: 1,
    filePath: '/tmp/part_0001.opus',
    startMs: 0,
    endMs: 300000,
    finalized: true,
  ));

  final queue = TranscriptionQueue(
    engine: const _HangingEngine(),
    segments: segments,
    transcripts: transcripts,
  );
  await queue.drain(); // bleibt in der Engine hängen
}
