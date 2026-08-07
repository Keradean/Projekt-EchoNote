/// EchoNote — Domänenmodell: Entitäten, Interfaces, Policies (framework-frei).
///
/// Baut auf `docs/architecture/05-datenmodell.md` (v1) und `06-api-konzept.md`.
/// Die frühere kombinierte `AiEngine` ist hier in `TranscriptionEngine` und
/// `SummaryEngine` aufgeteilt, passend zu den Packages `transcription`/`ai_engine`.
library;

import 'package:echonote_common/echonote_common.dart';

// Die Grounding-Typen gehören zum Vertrag der Zusammenfassung (siehe [Summary]),
// deshalb hier auch importiert und nicht nur re-exportiert.
import 'src/grounding.dart';

// Voll re-exportieren, damit Konsumenten von `domain` alle Basis-Typen
// (Result/Ok/Err, AppError, ErrorCodes, IDs, Logging) ohne Zusatzimport haben.
export 'package:echonote_common/echonote_common.dart';
export 'src/audio_locator.dart';
export 'src/chat.dart';
export 'src/grounding.dart';
export 'src/retrieval.dart';
export 'src/runtime_profile.dart';
export 'src/timecode.dart';

// ===========================================================================
// Enums
// ===========================================================================

enum RecordingStatus { idle, recording, paused, stopping, finalizing, done, recovering }

enum TranscriptionStatus {
  pending,
  inProgress,
  transcribed,
  qualityChecked,
  indexed,
  failed,
  deadLetter,
}

enum ModelKind { whisper, llm }

// ===========================================================================
// Value Objects
// ===========================================================================

/// Rückverweis auf die Originalaufnahme (Kern der Nachvollziehbarkeit, Kap. 04/05).
final class AudioRef {
  const AudioRef({required this.segmentId, required this.offsetMs});
  final SegmentId segmentId;
  final int offsetMs;
}

// ===========================================================================
// Entitäten (immutable, vgl. Kap. 05)
// ===========================================================================

final class Project {
  const Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.storagePath,
    this.defaultLanguage = 'de',
  });

  final ProjectId id;
  final String name;
  final DateTime createdAt;
  final String storagePath;
  final String defaultLanguage;
}

final class Recording {
  const Recording({
    required this.id,
    required this.projectId,
    required this.title,
    required this.startedAt,
    this.endedAt,
    this.durationMs = 0,
    this.status = RecordingStatus.idle,
    this.sampleRate = 16000,
    this.channels = 1,
  });

  final RecordingId id;
  final ProjectId projectId;

  /// **Reine Anzeige.** Der Titel benennt die Aufnahme für Menschen; er hat
  /// nichts mit dem Speicherort zu tun.
  ///
  /// Die Trennung ist strikt und nicht verhandelbar: Der Ordner heißt nach der
  /// [id] (`audioDirFor`), die Segmente tragen absolute Pfade, und `audio_ref`
  /// verweist auf Segmente — nicht auf Namen. Umbenennen darf deshalb **keine**
  /// Datei anfassen. Täte es das, hinge an jedem Tippfehler im Namen die
  /// Auffindbarkeit des Audios.
  final String title;

  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationMs;
  final RecordingStatus status;
  final int sampleRate;
  final int channels;

  /// Ändert einzelne Felder und übernimmt **alle übrigen unverändert**.
  ///
  /// Der Grund ist ein konkreter Fehler, den es sonst gäbe: Umbenennen und
  /// Verschieben ändern je ein Feld, mussten die Entität bisher aber von Hand
  /// neu zusammensetzen (so noch in `finishRecordingProvider`). Wer dabei ein
  /// Feld vergisst — oder wer später eine Spalte hinzufügt und die Aufrufstelle
  /// übersieht — löscht es still: `upsert` schreibt die **ganze** Zeile.
  ///
  /// `endedAt` lässt sich hier bewusst nicht auf `null` zurücksetzen. Eine
  /// beendete Aufnahme wird nicht wieder unbeendet; ein Sentinel-Wert für einen
  /// Fall, den es nicht gibt, wäre nur eine weitere Fehlerquelle.
  Recording copyWith({
    ProjectId? projectId,
    String? title,
    DateTime? startedAt,
    DateTime? endedAt,
    int? durationMs,
    RecordingStatus? status,
    int? sampleRate,
    int? channels,
  }) =>
      Recording(
        id: id,
        projectId: projectId ?? this.projectId,
        title: title ?? this.title,
        startedAt: startedAt ?? this.startedAt,
        endedAt: endedAt ?? this.endedAt,
        durationMs: durationMs ?? this.durationMs,
        status: status ?? this.status,
        sampleRate: sampleRate ?? this.sampleRate,
        channels: channels ?? this.channels,
      );
}

final class Segment {
  const Segment({
    required this.id,
    required this.recordingId,
    required this.index,
    required this.filePath,
    required this.startMs,
    required this.endMs,
    this.byteSize = 0,
    this.sha256,
    this.finalized = false,
    this.transcriptionStatus = TranscriptionStatus.pending,
    this.transcriptionAttempts = 0,
  });

  final SegmentId id;
  final RecordingId recordingId;
  final int index;
  final String filePath;
  final int startMs;
  final int endMs;
  final int byteSize;
  final String? sha256;
  final bool finalized;
  final TranscriptionStatus transcriptionStatus;

  /// Fehlversuche der Transkription. Muss **persistiert** sein, sonst würde ein
  /// Neustart die Retry-Bilanz zurücksetzen und ein dauerhaft kaputtes Segment
  /// endlos wiederholt.
  final int transcriptionAttempts;

  Segment copyWith({
    TranscriptionStatus? transcriptionStatus,
    int? transcriptionAttempts,
  }) =>
      Segment(
        id: id,
        recordingId: recordingId,
        index: index,
        filePath: filePath,
        startMs: startMs,
        endMs: endMs,
        byteSize: byteSize,
        sha256: sha256,
        finalized: finalized,
        transcriptionStatus: transcriptionStatus ?? this.transcriptionStatus,
        transcriptionAttempts:
            transcriptionAttempts ?? this.transcriptionAttempts,
      );
}

final class TranscriptSentence {
  const TranscriptSentence({
    required this.id,
    required this.recordingId,
    required this.segmentId,
    required this.text,
    required this.startMs,
    required this.endMs,
    required this.confidence,
    required this.audioRef,
    this.isUncertain = false,
    this.model = '',
    this.editedByUser = false,
  });

  final SentenceId id;
  final RecordingId recordingId;
  final SegmentId segmentId;
  final String text;
  final int startMs;
  final int endMs;
  final double confidence;
  final AudioRef audioRef;
  final bool isUncertain;
  final String model;
  final bool editedByUser;
}

/// Eine fertige Zusammenfassung — **mit ihren Belegen**, nicht als Fließtext.
///
/// Flacher Text wäre hier der eigentliche Fehler: Er ließe genau das weg, was
/// die Zusammenfassung überprüfbar macht. Alles, was die Oberfläche in M6
/// anzeigt, muss deshalb auch durch den Vertrag tragen und in den Export
/// gelangen — Belege, geerbte Unsicherheit, verworfene Aussagen, Fehlstellen
/// und die Offenlegung der Prüftiefe.
final class Summary {
  const Summary({
    required this.id,
    required this.recordingId,
    required this.createdAt,
    required this.result,
    this.gaps = const [],
    this.level = 'standard',
    this.model = '',
    this.basedOnTranscriptHash = '',
  });

  final SummaryId id;
  final RecordingId recordingId;
  final DateTime createdAt;

  /// Angenommene Aussagen samt Quellsätzen, verworfene Aussagen und die
  /// Gesamtbewertung — das geprüfte Ergebnis des Grounding-Tors.
  final GroundingResult result;

  /// Abschnitte der Aufnahme, die nicht verarbeitet werden konnten. Nicht leer
  /// heißt: Diese Zusammenfassung deckt die Aufnahme **nicht vollständig** ab.
  final List<UnprocessedSection> gaps;

  final String level;
  final String model;
  final String basedOnTranscriptHash;

  bool get isIncomplete => gaps.isNotEmpty;

  /// Muss mit jeder Ausgabe mitgehen — auch beim Export (siehe
  /// [GroundingDisclosure]).
  String get disclosure => GroundingDisclosure.text;

  /// Reine Textfassung ohne Belege. **Nur** für Stellen gedacht, die keine
  /// Struktur tragen können (Volltextsuche über Zusammenfassungen); nie als
  /// Ersatz für [result], denn sie verliert genau die Nachprüfbarkeit.
  String get plainText =>
      result.accepted.map((c) => '- ${c.text}').join('\n');
}

// ===========================================================================
// Request-/Ergebnis-Formen (Kap. 06)
// ===========================================================================

final class TranscribeRequest {
  const TranscribeRequest({
    required this.segmentPath,
    this.segmentId,
    this.recordingId,
    this.segmentStartMs = 0,
    this.language = 'de',
    this.model = '',
    this.vad = true,
  });

  final String segmentPath;

  /// Kontext für die Rückverfolgbarkeit: Ohne Segment-ID und Startversatz auf der
  /// Gesamtzeitachse lässt sich kein korrekter `audio_ref` bilden.
  final SegmentId? segmentId;
  final RecordingId? recordingId;
  final int segmentStartMs;

  final String language;
  final String model;
  final bool vad;
}

final class SummarizeRequest {
  const SummarizeRequest({required this.recordingId, this.level = 'standard'});
  final RecordingId recordingId;
  final String level;
}

final class SearchHit {
  const SearchHit({
    required this.sentenceId,
    required this.recordingId,
    required this.snippet,
    required this.audioRef,
    required this.score,
  });
  final SentenceId sentenceId;
  final RecordingId recordingId;
  final String snippet;
  final AudioRef audioRef;
  final double score;
}

// ===========================================================================
// Policies (Anti-Halluzination, Kap. 11/12)
// ===========================================================================

/// Entscheidet, ob ein Satz als unsicher gilt. Schwelle zentral, an echten
/// Transkripten kalibrierbar (v1: eine Schwelle; feinere Stufen sind v2).
final class ConfidencePolicy {
  const ConfidencePolicy({this.uncertaintyThreshold = 0.6});
  final double uncertaintyThreshold;

  bool isUncertain(double confidence) => confidence < uncertaintyThreshold;
}

// ===========================================================================
// Interfaces (Verträge — Implementierungen in den jeweiligen Packages)
// ===========================================================================

abstract interface class RecordingController {
  Future<Result<void>> start(ProjectId project);
  Future<Result<void>> pause();
  Future<Result<void>> resume();
  Future<Result<void>> stop();
  Stream<RecordingStatus> status();
}

abstract interface class TranscriptionEngine {
  Stream<TranscriptSentence> transcribe(TranscribeRequest req);
}

abstract interface class SummaryEngine {
  Future<Result<Summary>> summarize(SummarizeRequest req);
}

abstract interface class ModelManager {
  Future<Result<void>> load(ModelKind kind);
  Future<Result<void>> unload(ModelKind kind);
  ModelKind? get active;
}

/// Schreibt Projektinhalte als Datei in den Projektordner (M7).
///
/// Beide Formate liefern den **Pfad der geschriebenen Datei**. Das Artefakt
/// verlässt das Programm — die Ehrlichkeit muss deshalb **im Dokument** stehen,
/// nicht nur in der Oberfläche: Belege je Aussage, `[Unklare Passage]`-Marken,
/// der Disclosure-Hinweis und ein Vermerk, wenn die Zusammenfassung
/// unvollständig ist.
abstract interface class Exporter {
  Future<Result<String>> exportMarkdown(ProjectId project);
  Future<Result<String>> exportJson(ProjectId project);
}

/// Was ein Löschvorgang treffen **würde** — Grundlage der Bestätigungsabfrage.
final class ErasePreview {
  const ErasePreview({
    required this.projectName,
    required this.recordings,
    required this.sentences,
    required this.summaries,
    required this.audioFiles,
    required this.audioBytes,
  });

  final String projectName;
  final int recordings;
  final int sentences;
  final int summaries;
  final int audioFiles;
  final int audioBytes;
}

/// Was tatsächlich entfernt wurde.
final class EraseReport {
  const EraseReport({
    required this.recordings,
    required this.sentences,
    required this.summaries,
    required this.audioFilesDeleted,
    this.audioFilesFailed = const [],
  });

  final int recordings;
  final int sentences;
  final int summaries;
  final int audioFilesDeleted;

  /// Audiodateien, die **nicht** entfernt werden konnten (Rechte, Einhängepunkt
  /// weg). Nicht leer heißt: Auf der Platte liegt noch etwas. Das gehört gesagt,
  /// nicht verschwiegen — sonst verspräche die Rückmeldung mehr als geschah.
  final List<String> audioFilesFailed;

  bool get complete => audioFilesFailed.isEmpty;
}

/// Löscht ein Projekt **im Programm**: Datenbankinhalte samt Suchindizes und
/// die Audiodateien seiner Aufnahmen.
///
/// Die Datenlogik dafür entstand in M5.5 (Fremdschlüssel mit `CASCADE` +
/// Trigger bis in die FTS-Tabellen); dieser Vertrag gibt ihr eine bestätigbare
/// Oberfläche und die Dateiseite.
///
/// **Bewusst nicht „überall gelöscht":** Exportierte Dateien sind Artefakte des
/// Nutzers und bleiben liegen — er hat sie absichtlich aus dem Programm
/// herausgeschrieben, oft an einen anderen Ort. Die Bestätigung muss das sagen,
/// statt eine Vollständigkeit zu versprechen, die niemand einlösen kann.
abstract interface class ProjectEraser {
  Future<Result<ErasePreview>> preview(ProjectId project);
  Future<Result<EraseReport>> erase(ProjectId project);
}

/// Was das Löschen **einer** Aufnahme kostet.
///
/// Eigene Typen statt `ErasePreview` mitzubenutzen: Dort zählt „Aufnahmen", hier
/// zählen Segmente und ob eine Zusammenfassung daranhängt. Ein gemeinsamer Typ
/// zwänge einen der beiden Fälle, sich mit den Zahlen des anderen zu
/// beschreiben — und die Bestätigung nennt Zahlen, sie muss also genau sein.
final class RecordingErasePreview {
  const RecordingErasePreview({
    required this.title,
    required this.segments,
    required this.sentences,
    required this.hasSummary,
    required this.audioFiles,
    required this.audioBytes,
  });

  final String title;
  final int segments;
  final int sentences;

  /// Hängt eine Zusammenfassung daran, fällt ihre **ganze Belegkette** mit:
  /// Aussagen, Quellen, verworfene Aussagen, Fehlstellen.
  final bool hasSummary;

  final int audioFiles;
  final int audioBytes;
}

final class RecordingEraseReport {
  const RecordingEraseReport({
    required this.segments,
    required this.sentences,
    required this.summaries,
    required this.audioFilesDeleted,
    this.audioFilesFailed = const [],
  });

  final int segments;
  final int sentences;
  final int summaries;
  final int audioFilesDeleted;

  /// Dateien, die **nicht** entfernt werden konnten. Nicht leer heißt: Auf der
  /// Platte liegt noch etwas — und der Datensatz bleibt stehen, damit der
  /// Nutzer es sieht und wiederholen kann.
  final List<String> audioFilesFailed;

  bool get complete => audioFilesFailed.isEmpty;
}

/// Löscht **eine Aufnahme** im Programm.
///
/// Derselbe Weg wie beim Projekt, eine Ebene tiefer: Die Datenlogik leistet die
/// Datenbank (Fremdschlüssel mit `CASCADE` über Segmente, Sätze, Zusammenfassung
/// samt Belegkette; Trigger bis in **beide** Suchindizes, M5.5). Hier kommt nur
/// dazu, was die Datenbank nicht kennt: die Dateien.
///
/// **Kein zweiter Löschpfad in Dart.** Würde die Kaskade hier nachgebaut, wäre
/// genau das die Stelle, an der eines Tages ein neuer Index vergessen wird.
abstract interface class RecordingEraser {
  Future<Result<RecordingErasePreview>> preview(RecordingId recording);
  Future<Result<RecordingEraseReport>> erase(RecordingId recording);
}

abstract interface class ProjectRepository {
  Future<Result<void>> create(Project project);
  Future<Result<Project?>> byId(ProjectId id);
  Future<Result<List<Project>>> all();
  Future<Result<void>> delete(ProjectId id);
}

abstract interface class RecordingRepository {
  Future<Result<void>> upsert(Recording recording);
  Future<Result<Recording?>> byId(RecordingId id);
  Future<Result<List<Recording>>> byProject(ProjectId project);

  /// Entfernt die Aufnahme. Segmente, Sätze, Zusammenfassung und Belegkette
  /// fallen über die Fremdschlüssel-Kaskade mit, die Suchindizes über die
  /// Trigger aus M5.5 — hier wird **nichts davon nachgebaut**.
  Future<Result<void>> delete(RecordingId id);
}

abstract interface class SegmentRepository {
  Future<Result<void>> upsert(Segment segment);
  Future<Result<List<Segment>>> byRecording(RecordingId recording);
  Future<Result<List<Segment>>> pending();

  /// Segmente, die beim letzten Prozesstod mitten in `inProgress` standen.
  Future<Result<List<Segment>>> orphanedInProgress();

  /// Setzt verwaiste `inProgress`-Segmente auf `pending` zurück (Reclaim beim
  /// Start). Liefert die Anzahl der zurückgeholten Segmente.
  Future<Result<int>> reclaimOrphaned();
}

abstract interface class TranscriptRepository {
  Future<Result<void>> upsertSentences(List<TranscriptSentence> sentences);

  /// Ersetzt **alle** Sätze eines Segments atomar. Nötig für Idempotenz nach
  /// einem Absturz: ein teilweise geschriebenes Segment darf beim erneuten Lauf
  /// keine Altsätze zurücklassen.
  Future<Result<void>> replaceSegmentSentences(
    SegmentId segment,
    List<TranscriptSentence> sentences,
  );

  Future<Result<List<TranscriptSentence>>> byRecording(RecordingId recording);
  Future<Result<List<TranscriptSentence>>> bySegment(SegmentId segment);
  Future<Result<List<SearchHit>>> search(String query);
}

abstract interface class SummaryRepository {
  Future<Result<void>> upsert(Summary summary);
  Future<Result<Summary?>> byRecording(RecordingId recording);
}
