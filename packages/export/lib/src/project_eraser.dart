/// Sicheres Löschen eines Projekts (M7).
library;

import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';

/// Löscht Datenbankinhalte **und** die Audiodateien der Aufnahmen.
///
/// Die Datenseite leistet seit M5.5 die Datenbank selbst: Fremdschlüssel mit
/// `ON DELETE CASCADE` über die Besitzkette und Trigger, die den Cascade bis in
/// die FTS-Indizes verlängern. Hier wird sie **nicht nachgebaut** — ein zweiter
/// Löschpfad in Dart wäre genau die Stelle, an der ein neuer Index eines Tages
/// vergessen würde. Dieser Dienst ruft `ProjectRepository.delete` auf und
/// kümmert sich um das, was die Datenbank nicht kennt: die Dateien.
final class LocalProjectEraser implements ProjectEraser {
  const LocalProjectEraser({
    required this.projects,
    required this.recordings,
    required this.segments,
    required this.transcripts,
    required this.summaries,
  });

  final ProjectRepository projects;
  final RecordingRepository recordings;
  final SegmentRepository segments;
  final TranscriptRepository transcripts;
  final SummaryRepository summaries;

  @override
  Future<Result<ErasePreview>> preview(ProjectId project) async {
    final p = await projects.byId(project);
    if (p case Err(:final error)) return Err(error);
    final found = p.valueOrNull;
    if (found == null) return const Err(_unknownProject);

    final byProject = await recordings.byProject(project);
    if (byProject case Err(:final error)) return Err(error);
    final list = byProject.valueOrNull!;

    var sentences = 0;
    var summaryCount = 0;
    var audioFiles = 0;
    var audioBytes = 0;

    for (final r in list) {
      final segs = await segments.byRecording(r.id);
      if (segs case Err(:final error)) return Err(error);
      for (final s in segs.valueOrNull!) {
        final f = File(s.filePath);
        if (f.existsSync()) {
          audioFiles++;
          audioBytes += f.lengthSync();
        }
      }
      final sent = await transcripts.byRecording(r.id);
      if (sent case Err(:final error)) return Err(error);
      sentences += sent.valueOrNull!.length;

      final sum = await summaries.byRecording(r.id);
      if (sum case Err(:final error)) return Err(error);
      if (sum.valueOrNull != null) summaryCount++;
    }

    return Ok(ErasePreview(
      projectName: found.name,
      recordings: list.length,
      sentences: sentences,
      summaries: summaryCount,
      audioFiles: audioFiles,
      audioBytes: audioBytes,
    ));
  }

  /// Erst die Dateien, dann die Datenbank.
  ///
  /// Diese Reihenfolge ist Absicht: Schlägt das Löschen einer Datei fehl,
  /// stehen die Datensätze noch — der Nutzer sieht das Projekt weiterhin und
  /// kann es erneut versuchen. Andersherum bliebe eine **unsichtbare**
  /// Audiodatei zurück, von der niemand mehr etwas weiß. Bei einer
  /// Datenschutzfunktion ist der sichtbare Rest der bessere Fehlerfall.
  @override
  Future<Result<EraseReport>> erase(ProjectId project) async {
    final before = await preview(project);
    if (before case Err(:final error)) return Err(error);
    final counts = before.valueOrNull!;

    final byProject = await recordings.byProject(project);
    if (byProject case Err(:final error)) return Err(error);

    final deleted = <String>[];
    final failed = <String>[];
    for (final r in byProject.valueOrNull!) {
      final segs = await segments.byRecording(r.id);
      if (segs case Err(:final error)) return Err(error);
      for (final s in segs.valueOrNull!) {
        final f = File(s.filePath);
        if (!f.existsSync()) continue;
        try {
          f.deleteSync();
          deleted.add(s.filePath);
        } catch (_) {
          failed.add(s.filePath);
        }
      }
    }

    final removed = await projects.delete(project);
    if (removed case Err(:final error)) return Err(error);

    return Ok(EraseReport(
      recordings: counts.recordings,
      sentences: counts.sentences,
      summaries: counts.summaries,
      audioFilesDeleted: deleted.length,
      audioFilesFailed: failed,
    ));
  }
}

const _unknownProject = AppError(
  code: ErrorCodes.notFound,
  userMessage: 'Dieses Projekt gibt es nicht (mehr).',
);
