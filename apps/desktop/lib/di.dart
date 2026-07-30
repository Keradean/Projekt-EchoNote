/// Composition Root: verdrahtet die Domain-Verträge über Riverpod-DI.
///
/// Stand M3: Aufnahme, Persistenz, Transkription und Modell-Lifecycle sind echt.
/// Stub bleibt nur, was noch nicht gebaut ist (Zusammenfassung = M6, Export = M7).
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:echonote_ai_engine/echonote_ai_engine.dart';
import 'package:echonote_audio_engine/echonote_audio_engine.dart';
// Nur die Implementierungen — die Entitäten kommen aus `domain`, sonst
// kollidieren die gleichnamigen Drift-Datenklassen (`Summary`, `Project`, …).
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
import 'package:echonote_model_manager/echonote_model_manager.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config.dart';

final configProvider =
    Provider<EchoNoteConfig>((ref) => EchoNoteConfig.fromEnvironment());

// ---------------------------------------------------------------------------
// Persistenz (M1) — Datei-DB am gewählten Speicherort
// ---------------------------------------------------------------------------

final databaseProvider = Provider<EchoNoteDatabase>((ref) {
  final config = ref.watch(configProvider);
  Directory(config.storageDir).createSync(recursive: true);
  final db = EchoNoteDatabase(NativeDatabase(File(config.databasePath)));
  ref.onDispose(db.close);
  return db;
});

final projectRepositoryProvider = Provider<ProjectRepository>(
    (ref) => DriftProjectRepository(ref.watch(databaseProvider)));
final recordingRepositoryProvider = Provider<RecordingRepository>(
    (ref) => DriftRecordingRepository(ref.watch(databaseProvider)));
final segmentRepositoryProvider = Provider<SegmentRepository>(
    (ref) => DriftSegmentRepository(ref.watch(databaseProvider)));
final transcriptRepositoryProvider = Provider<TranscriptRepository>(
    (ref) => DriftTranscriptRepository(ref.watch(databaseProvider)));
final summaryRepositoryProvider = Provider<SummaryRepository>(
    (ref) => DriftSummaryRepository(ref.watch(databaseProvider)));

// ---------------------------------------------------------------------------
// Aufnahme (M2)
// ---------------------------------------------------------------------------

final recordingControllerProvider = Provider<RecordingController>((ref) {
  final config = ref.watch(configProvider);
  final c = AudioRecordingController(
    audioDir: config.audioDir,
    source: FfmpegPcmSource(),
    encoder: const FfmpegOpusEncoder(),
    segmentRepository: ref.watch(segmentRepositoryProvider),
  );
  ref.onDispose(c.dispose);
  return c;
});

// ---------------------------------------------------------------------------
// Transkription + Modell-Lifecycle (M3)
// ---------------------------------------------------------------------------

final whisperRunnerProvider = Provider<WhisperRunner>((ref) {
  final config = ref.watch(configProvider);
  return WhisperCliRunner(WhisperOptions(
    binaryPath: config.whisperBinary,
    modelPath: config.whisperModel,
    // Fehlt das VAD-Modell, bleibt nur der Schwellen-Schutz — dann können
    // Stille-Passagen weiterhin Phantomtext erzeugen.
    vadModelPath: config.vadModelPresent ? config.vadModel : null,
  ));
});

final transcriptionEngineProvider = Provider<TranscriptionEngine>((ref) =>
    WhisperTranscriptionEngine(runner: ref.watch(whisperRunnerProvider)));

final modelManagerProvider =
    Provider<ModelManager>((ref) => SequentialModelManager());

final transcriptionQueueProvider = Provider<TranscriptionQueue>((ref) =>
    TranscriptionQueue(
      engine: ref.watch(transcriptionEngineProvider),
      segments: ref.watch(segmentRepositoryProvider),
      transcripts: ref.watch(transcriptRepositoryProvider),
    ));

/// Der v1-Ablauf: Transkription läuft **unter der Modell-Sperre**, damit während
/// dieser Zeit kein LLM geladen werden kann (FLOOR-OOM-Absicherung, Kap. 09).
final runTranscriptionProvider = Provider<Future<QueueRunResult> Function()>((ref) {
  final manager = ref.watch(modelManagerProvider) as SequentialModelManager;
  final queue = ref.watch(transcriptionQueueProvider);
  return () async {
    final result = await manager.withModel(
      ModelKind.whisper,
      () => queue.drain(),
    );
    return result.fold(
      (r) => r,
      (e) => const QueueRunResult(
          reclaimed: 0, transcribed: 0, failed: 0, deadLettered: 0),
    );
  };
});

// ---------------------------------------------------------------------------
// Zusammenfassung (M6)
// ---------------------------------------------------------------------------

final llamaRunnerProvider = Provider<LlamaRunner>((ref) {
  final config = ref.watch(configProvider);
  return LlamaCliRunner(LlamaOptions(
    binaryPath: config.llamaBinary,
    modelPath: config.llmModel,
  ));
});

final summarizerProvider = Provider<GroundedSummarizer>(
    (ref) => GroundedSummarizer(runner: ref.watch(llamaRunnerProvider)));

/// Der Domain-Vertrag, jetzt echt (M7): Er erzeugt die Zusammenfassung **und**
/// speichert sie mit ihren Belegen. Die Oberfläche geht seitdem durch den
/// Vertrag statt am Vertrag vorbei.
final summaryEngineProvider = Provider<SummaryEngine>((ref) =>
    GroundedSummaryEngine(
      transcripts: ref.watch(transcriptRepositoryProvider),
      summaries: ref.watch(summaryRepositoryProvider),
      summarizer: ref.watch(summarizerProvider),
    ));

/// Der v1-Ablauf: Die Zusammenfassung läuft **unter der Modell-Sperre**.
///
/// Damit ist ausgeschlossen, dass Whisper (≈1,8 GB) und das 7B-Modell (≈7,5 GB)
/// gleichzeitig im Speicher liegen — auf dem FLOOR mit 16 GB wäre das der
/// OOM-Fall (Invariante 1, Kap. 09). Die Sperre ist derselbe Mechanismus wie
/// bei der Transkription, nicht eine zweite Variante davon.
final runSummaryProvider =
    Provider<Future<Result<Summary>> Function(RecordingId)>((ref) {
  final manager = ref.watch(modelManagerProvider) as SequentialModelManager;
  final engine = ref.watch(summaryEngineProvider);
  return (recordingId) async {
    final locked = await manager.withModel(
      ModelKind.llm,
      () => engine.summarize(SummarizeRequest(recordingId: recordingId)),
    );
    // Zwei Ergebnisebenen: Die Sperre kann scheitern (Modell nicht ladbar) und
    // der Lauf selbst kann scheitern. Beides ist ein Fehler für die Oberfläche.
    return locked.fold((inner) => inner, Err.new);
  };
});

/// Bereits gespeicherte Zusammenfassung — ein zweiter Lauf kostet Minuten.
final storedSummaryProvider =
    FutureProvider.family<Summary?, RecordingId>((ref, id) async =>
        (await ref.watch(summaryRepositoryProvider).byRecording(id))
            .valueOrNull);

// ---------------------------------------------------------------------------
// Export + sicheres Löschen (M7)
// ---------------------------------------------------------------------------

final exporterProvider = Provider<Exporter>((ref) => FileExporter(
      projects: ref.watch(projectRepositoryProvider),
      recordings: ref.watch(recordingRepositoryProvider),
      segments: ref.watch(segmentRepositoryProvider),
      transcripts: ref.watch(transcriptRepositoryProvider),
      summaries: ref.watch(summaryRepositoryProvider),
      outputDir: ref.watch(configProvider).exportDir,
    ));

final projectEraserProvider = Provider<ProjectEraser>((ref) =>
    LocalProjectEraser(
      projects: ref.watch(projectRepositoryProvider),
      recordings: ref.watch(recordingRepositoryProvider),
      segments: ref.watch(segmentRepositoryProvider),
      transcripts: ref.watch(transcriptRepositoryProvider),
      summaries: ref.watch(summaryRepositoryProvider),
    ));

final projectsProvider = FutureProvider<List<Project>>((ref) async =>
    (await ref.watch(projectRepositoryProvider).all())
        .fold((p) => p, (_) => const []));

final recordingsProvider =
    FutureProvider.family<List<Recording>, ProjectId>((ref, id) async =>
        (await ref.watch(recordingRepositoryProvider).byProject(id))
            .fold((r) => r, (_) => const []));
