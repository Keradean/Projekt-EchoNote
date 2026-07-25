/// Composition Root (M0): verdrahtet Domain-Verträge über Riverpod-DI.
/// v1-Implementierungen: Drift-Repos (M1) + Engine-Stubs (M2/M3/M6/M7 ersetzen sie).
library;

import 'package:echonote_ai_engine/echonote_ai_engine.dart';
import 'package:echonote_audio_engine/echonote_audio_engine.dart';
import 'package:echonote_database/echonote_database.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_export/echonote_export.dart';
import 'package:echonote_model_manager/echonote_model_manager.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// M0: In-Memory-DB. In M2 ersetzt durch eine Datei-DB am gewählten Speicherort.
final databaseProvider = Provider<EchoNoteDatabase>((ref) {
  final db = EchoNoteDatabase.memory();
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

// Engines: M0-Stubs, in späteren Modulen durch native Implementierungen ersetzt.
final recordingControllerProvider =
    Provider<RecordingController>((ref) => const StubRecordingController());
final transcriptionEngineProvider =
    Provider<TranscriptionEngine>((ref) => const StubTranscriptionEngine());
final summaryEngineProvider =
    Provider<SummaryEngine>((ref) => const StubSummaryEngine());
final modelManagerProvider =
    Provider<ModelManager>((ref) => SequentialModelManager());
final exporterProvider = Provider<Exporter>((ref) => const StubExporter());
