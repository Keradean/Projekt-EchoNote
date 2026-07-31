/// Sicheres Löschen **einer** Aufnahme (5.2).
///
/// Das Gegenstück zu [LocalProjectEraser] eine Ebene tiefer — und bewusst nach
/// demselben Muster gebaut: Die Datenseite leistet die Datenbank (Kaskade über
/// Segmente, Sätze, Zusammenfassung samt Belegkette; Trigger bis in beide
/// Suchindizes, M5.5). Hier steht nur, was die Datenbank nicht kennt: die
/// Dateien.
library;

import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';

final class LocalRecordingEraser implements RecordingEraser {
  const LocalRecordingEraser({
    required this.recordings,
    required this.segments,
    required this.transcripts,
    required this.summaries,
    required this.audioDirOf,
  });

  final RecordingRepository recordings;
  final SegmentRepository segments;
  final TranscriptRepository transcripts;
  final SummaryRepository summaries;

  /// Der Ordner **dieser** Aufnahme (`audioDirFor` aus der App-Konfiguration).
  ///
  /// Wird hereingereicht statt hier gebaut: Wo die Daten liegen, entscheidet
  /// genau eine Stelle in der App (E3 der Windows-Landkarte). Dieses Package
  /// kennt keine Speicherorte.
  final String Function(RecordingId) audioDirOf;

  @override
  Future<Result<RecordingErasePreview>> preview(RecordingId recording) async {
    final found = await recordings.byId(recording);
    if (found case Err(:final error)) return Err(error);
    final rec = found.valueOrNull;
    if (rec == null) return const Err(_unknownRecording);

    final segs = await segments.byRecording(recording);
    if (segs case Err(:final error)) return Err(error);

    var audioFiles = 0;
    var audioBytes = 0;
    for (final s in segs.valueOrNull!) {
      final f = File(s.filePath);
      if (!f.existsSync()) continue;
      audioFiles++;
      audioBytes += f.lengthSync();
    }

    final sentences = await transcripts.byRecording(recording);
    if (sentences case Err(:final error)) return Err(error);

    final summary = await summaries.byRecording(recording);
    if (summary case Err(:final error)) return Err(error);

    return Ok(RecordingErasePreview(
      title: rec.title,
      segments: segs.valueOrNull!.length,
      sentences: sentences.valueOrNull!.length,
      hasSummary: summary.valueOrNull != null,
      audioFiles: audioFiles,
      audioBytes: audioBytes,
    ));
  }

  /// Erst die Dateien, dann die Datenbank.
  ///
  /// Dieselbe Reihenfolge wie beim Projekt und aus demselben Grund: Scheitert
  /// eine Datei, stehen die Datensätze noch — die Aufnahme bleibt sichtbar und
  /// der Versuch wiederholbar. Andersherum bliebe eine **unsichtbare** Datei
  /// zurück, von der niemand mehr weiß. Bei einer Datenschutzfunktion ist der
  /// sichtbare Rest der bessere Fehlerfall.
  @override
  Future<Result<RecordingEraseReport>> erase(RecordingId recording) async {
    final before = await preview(recording);
    if (before case Err(:final error)) return Err(error);
    final counts = before.valueOrNull!;

    final segs = await segments.byRecording(recording);
    if (segs case Err(:final error)) return Err(error);

    var deleted = 0;
    final failed = <String>[];
    for (final s in segs.valueOrNull!) {
      final f = File(s.filePath);
      if (!f.existsSync()) continue;
      try {
        f.deleteSync();
        deleted++;
      } catch (_) {
        failed.add(s.filePath);
      }
    }

    // Der Ordner der Aufnahme muss mit weg, und zwar nicht aus Ordnungsliebe:
    // Beim Programmstart durchsucht die Wiederherstellung **alle** Ordner unter
    // `audio/` nach liegengebliebenem Scratch (Invariante 3). Bliebe der Ordner
    // einer gelöschten Aufnahme mit einem `.pcm` darin stehen, versuchte sie,
    // Segmente für eine Aufnahme zu retten, die es nicht mehr gibt.
    final dir = Directory(audioDirOf(recording));
    if (dir.existsSync()) {
      // Sicherung gegen den teuersten denkbaren Tippfehler: rekursiv gelöscht
      // wird nur ein Ordner, der auch nach dieser Aufnahme heißt.
      if (dir.path.split(Platform.pathSeparator).last != recording.value) {
        failed.add(dir.path);
      } else {
        try {
          dir.deleteSync(recursive: true);
        } catch (_) {
          failed.add(dir.path);
        }
      }
    }

    final removed = await recordings.delete(recording);
    if (removed case Err(:final error)) return Err(error);

    return Ok(RecordingEraseReport(
      segments: counts.segments,
      sentences: counts.sentences,
      summaries: counts.hasSummary ? 1 : 0,
      audioFilesDeleted: deleted,
      audioFilesFailed: failed,
    ));
  }
}

const _unknownRecording = AppError(
  code: ErrorCodes.notFound,
  userMessage: 'Diese Aufnahme gibt es nicht (mehr).',
);
