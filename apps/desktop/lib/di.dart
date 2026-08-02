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

/// Aufnahmesteuerung **je Aufnahme**.
///
/// Zwei Dinge, die erst mit der Oberfläche zusammenkamen (M8):
/// - Der eigene Ordner je Aufnahme (siehe `EchoNoteConfig.audioDirFor`).
/// - Die `recordingId`. Ohne sie schreibt die Engine zwar Dateien, **persistiert
///   aber keine Segmente** — sie hätte kein Ziel für den Fremdschlüssel. Bis M7
///   war der Provider ohne ID verdrahtet; die Aufnahme wäre auf der Platte
///   entstanden und in der Datenbank unsichtbar geblieben.
///
/// Bewusst der konkrete Typ statt `RecordingController`: Die Oberfläche braucht
/// den Segment-Strom für die Live-Anzeige, den der v1-Vertrag nicht führt.
/// Dieselbe Asymmetrie wie bei `SequentialModelManager`.
final recordingControllerProvider =
    Provider.family<AudioRecordingController, RecordingId>((ref, recording) {
  final config = ref.watch(configProvider);
  final c = AudioRecordingController(
    audioDir: config.audioDirFor(recording),
    source: FfmpegPcmSource(),
    encoder: const FfmpegOpusEncoder(),
    segmentRepository: ref.watch(segmentRepositoryProvider),
    recordingId: recording,
  );
  ref.onDispose(c.dispose);
  return c;
});

/// Legt die Aufnahme an, **bevor** ein Byte geschrieben wird.
///
/// Reihenfolge mit Absicht: Segmente tragen einen Fremdschlüssel auf die
/// Aufnahme (M5.5). Existierte die Zeile noch nicht, würde das erste fertige
/// Segment beim Speichern abgewiesen — die Datei läge da, der Datensatz fehlte.
final startRecordingProvider =
    Provider<Future<Result<Recording>> Function(ProjectId)>((ref) {
  final repo = ref.watch(recordingRepositoryProvider);
  return (project) async {
    final now = DateTime.now();
    final recording = Recording(
      id: RecordingId('rec-${now.microsecondsSinceEpoch}'),
      projectId: project,
      title: defaultRecordingTitle(now),
      startedAt: now,
      status: RecordingStatus.recording,
    );
    final saved = await repo.upsert(recording);
    if (saved case Err(:final error)) return Err(error);
    return Ok(recording);
  };
});

/// Schließt die Aufnahme ab: Dauer und Endzeit festhalten.
///
/// Über `copyWith`, nicht durch Neubau: `upsert` schreibt die **ganze** Zeile,
/// ein hier vergessenes Feld wäre also gelöscht statt unverändert.
final finishRecordingProvider =
    Provider<Future<Result<void>> Function(Recording, int)>((ref) {
  final repo = ref.watch(recordingRepositoryProvider);
  return (recording, durationMs) => repo.upsert(recording.copyWith(
        endedAt: DateTime.now(),
        durationMs: durationMs,
        status: RecordingStatus.done,
      ));
});

/// Der Vorgabename einer Aufnahme.
///
/// An **einer** Stelle, weil er zweimal gebraucht wird: beim Anlegen und als
/// Rückfall, wenn jemand den Namen leer lässt. Zwei Fassungen desselben Formats
/// liefen unweigerlich auseinander, und der Nutzer sähe zwei Sorten Namen für
/// dieselbe Sache.
String defaultRecordingTitle(DateTime startedAt) =>
    'Aufnahme vom ${_dateLabel(startedAt)}';

/// Benennt eine Aufnahme um — **nur die Anzeige**.
///
/// Ausdrücklich nicht angefasst: der Ordner `audioDirFor(id)`, die Dateipfade
/// der Segmente und die `audio_ref`-Verweise. Der Name ist Beschriftung, die ID
/// ist der Speicherort; wer beides koppelt, macht jeden Tippfehler zu einem
/// Datenverlust.
///
/// Ein leerer Name wird nicht gespeichert, sondern durch den Vorgabenamen
/// ersetzt: Eine namenlose Zeile in der Liste wäre für den Nutzer nicht mehr
/// auseinanderzuhalten — und `title` ist in der Datenbank `NOT NULL`.
final renameRecordingProvider =
    Provider<Future<Result<Recording>> Function(Recording, String)>((ref) {
  final repo = ref.watch(recordingRepositoryProvider);
  return (recording, name) async {
    final trimmed = name.trim();
    final renamed = recording.copyWith(
      title: trimmed.isEmpty ? defaultRecordingTitle(recording.startedAt) : trimmed,
    );
    final saved = await repo.upsert(renamed);
    if (saved case Err(:final error)) return Err(error);
    return Ok(renamed);
  };
});

/// Stellt beim Start liegengebliebene Aufnahmen wieder her (Invariante 3).
///
/// Seit jede Aufnahme einen eigenen Ordner hat, genügt `recoverPending()` einer
/// einzelnen Steuerung nicht mehr — es muss **jeder** Ordner angesehen werden.
/// Sonst bliebe genau der Absturzfall liegen, für den das Scratch-Modell
/// überhaupt gebaut wurde: Die Segmente lägen als PCM auf der Platte und
/// tauchten nie wieder auf, weil niemand mehr in diesen Ordner schaut.
///
/// Jede Wiederherstellung läuft unter **ihrer eigenen** Aufnahme-ID — die
/// Segmente einer abgestürzten Sitzung dürfen nicht der nächsten zugeschlagen
/// werden.
final recoverPendingRecordingsProvider = FutureProvider<int>((ref) async {
  final config = ref.watch(configProvider);
  final root = Directory(config.audioDir);
  if (!root.existsSync()) return 0;

  var recovered = 0;
  for (final dir in root.listSync().whereType<Directory>()) {
    final scratch = Directory('${dir.path}/.scratch');
    if (!scratch.existsSync()) continue;
    final leftovers = scratch
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.pcm') && f.lengthSync() > 0);
    if (leftovers.isEmpty) continue;

    final id = RecordingId(dir.path.split(Platform.pathSeparator).last);
    final segments = await ref.read(recordingControllerProvider(id)).recoverPending();
    recovered += segments.length;
  }
  return recovered;
});

String _dateLabel(DateTime d) {
  String p(int v) => v.toString().padLeft(2, '0');
  return '${p(d.day)}.${p(d.month)}.${d.year}, ${p(d.hour)}:${p(d.minute)}';
}

// ---------------------------------------------------------------------------
// Transkription + Modell-Lifecycle (M3)
// ---------------------------------------------------------------------------

/// Welches Whisper-Binary zu dieser Maschine passt — **einmal** bestimmt.
///
/// Bewusst allgemein und nicht als GPU-Sonderfall: Dieselbe Wahl trennt später
/// CPU-Windows von CUDA-Windows (`docs/architecture/WINDOWS-PORTABILITAET.md`,
/// E1/E4). Deshalb ein Profil und kein `if`.
///
/// Die Prüfung ist synchron (`Process.runSync` auf `--help`) und kostet einige
/// Millisekunden. Sie läuft beim ersten Zugriff, nicht beim Programmstart —
/// wer nie transkribiert, zahlt sie nie.
final runtimeProfileProvider = Provider<RuntimeProfile>((ref) {
  final config = ref.watch(configProvider);
  return WhisperRuntimeProbe(
    cpuBinary: config.whisperBinary,
    cudaBinary: config.whisperCudaBinary,
    forceCpu: config.forceCpu,
  ).choose();
});

final whisperRunnerProvider = Provider<WhisperRunner>((ref) {
  final config = ref.watch(configProvider);
  final profile = ref.watch(runtimeProfileProvider);
  return WhisperCliRunner(WhisperOptions(
    // Aus dem Profil, nicht aus der Konfiguration: Welches Binary hier steht,
    // hat die Erkennung entschieden.
    binaryPath: profile.whisperBinary,
    accelerator: profile.accelerator,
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
///
/// Gibt das `Result` weiter, statt einen Fehlschlag der Sperre als Null-Lauf zu
/// tarnen: Ein nicht ladbares Modell sah vorher aus wie "nichts zu tun".
final runTranscriptionProvider =
    Provider<Future<Result<QueueRunResult>> Function()>((ref) {
  final manager = ref.watch(modelManagerProvider) as SequentialModelManager;
  final queue = ref.watch(transcriptionQueueProvider);
  return () => manager.withModel(ModelKind.whisper, () => queue.drain());
});

/// Sätze + Segmente einer Aufnahme, daraus der Locator für den Audio-Sprung.
///
/// Steht bewusst **hier** und nicht in der Seite: Der Transkriptionslauf (siehe
/// `transcription_run.dart`) muss ihn auffrischen können, auch wenn gerade
/// keine Seite offen ist, die ihn zeigt.
///
/// `autoDispose` ist der zweite Riegel: Ohne ihn blieb ein einmal gelesenes
/// leeres Ergebnis für die gesamte Programmlaufzeit im Cache — beim ersten
/// echten Gebrauch stand deshalb „Noch kein Transkript vorhanden", während die
/// Sätze längst in der Datenbank lagen.
final transcriptProvider = FutureProvider.autoDispose.family<
    ({List<TranscriptSentence> sentences, AudioLocator locator}),
    RecordingId>((ref, recordingId) async {
  final sentences =
      await ref.watch(transcriptRepositoryProvider).byRecording(recordingId);
  final segments =
      await ref.watch(segmentRepositoryProvider).byRecording(recordingId);

  return (
    sentences: sentences.fold((s) => s, (_) => <TranscriptSentence>[]),
    locator: AudioLocator(segments.fold((s) => s, (_) => <Segment>[])),
  );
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

/// Verschiebt eine Aufnahme in ein anderes Projekt (5.3).
///
/// **Ein Feld, sonst nichts.** Die Projektzugehörigkeit steht ausschließlich in
/// `recordings.project_id`; alles darunter — Segmente, Sätze, Zusammenfassung,
/// Belegkette — hängt an der Aufnahme-ID, nicht am Projekt. Der Audio-Ordner
/// heißt nach der Aufnahme (`audioDirFor`), nicht nach dem Projekt.
///
/// Deshalb wird hier **keine Datei angefasst und keine Zeitachse berührt**. Ein
/// Verschieben, das Dateien umkopierte, müsste anschließend die Segmentpfade
/// nachziehen — und jeder dabei übersehene Pfad wäre ein Beleg, der ins Leere
/// zeigt. Das ist der teuerste Fehler, den dieses Programm machen könnte.
///
/// Der Zielprojekt-Fremdschlüssel prüft selbst, ob es das Projekt gibt: Ein
/// Verschieben ins Nichts scheitert, statt eine Waise zu erzeugen.
final moveRecordingProvider =
    Provider<Future<Result<Recording>> Function(Recording, ProjectId)>((ref) {
  final repo = ref.watch(recordingRepositoryProvider);
  return (recording, target) async {
    if (recording.projectId == target) return Ok(recording);
    final moved = recording.copyWith(projectId: target);
    final saved = await repo.upsert(moved);
    if (saved case Err(:final error)) return Err(error);
    return Ok(moved);
  };
});

/// Löschen **einer** Aufnahme (5.2) — derselbe Weg wie beim Projekt.
///
/// Der Ordner der Aufnahme kommt aus der Konfiguration, nicht aus dem
/// Export-Package: Wo Daten liegen, entscheidet genau eine Stelle.
final recordingEraserProvider = Provider<RecordingEraser>((ref) {
  final config = ref.watch(configProvider);
  return LocalRecordingEraser(
    recordings: ref.watch(recordingRepositoryProvider),
    segments: ref.watch(segmentRepositoryProvider),
    transcripts: ref.watch(transcriptRepositoryProvider),
    summaries: ref.watch(summaryRepositoryProvider),
    audioDirOf: config.audioDirFor,
  );
});

final projectsProvider = FutureProvider<List<Project>>((ref) async =>
    (await ref.watch(projectRepositoryProvider).all())
        .fold((p) => p, (_) => const []));

final recordingsProvider =
    FutureProvider.family<List<Recording>, ProjectId>((ref, id) async =>
        (await ref.watch(recordingRepositoryProvider).byProject(id))
            .fold((r) => r, (_) => const []));
