/// Das exportierbare Abbild eines Projekts (M7) — eine Form für beide Formate.
library;

import 'package:echonote_domain/echonote_domain.dart';

/// Alles, was zu einem Projekt gehört, in Lesereihenfolge.
///
/// Markdown und JSON entstehen aus **derselben** Struktur. Zwei getrennte
/// Sammelpfade wären die Stelle, an der ein Format still etwas verliert — etwa
/// die Unsicherheitsmarken oder die Fehlstellen —, ohne dass es auffällt.
final class ExportBundle {
  const ExportBundle({
    required this.project,
    required this.recordings,
    required this.exportedAt,
  });

  final Project project;
  final List<RecordingExport> recordings;
  final DateTime exportedAt;

  /// Muss in **jedes** Format (siehe [GroundingDisclosure]): Das Dokument
  /// verlässt das Programm und wird ohne die Oberfläche gelesen.
  String get disclosure => GroundingDisclosure.text;
}

final class RecordingExport {
  const RecordingExport({
    required this.recording,
    required this.segments,
    required this.sentences,
    this.summary,
  });

  final Recording recording;

  /// Nötig für die Rückverfolgbarkeit: Ohne die Segmente lässt sich ein
  /// `audio_ref` später keiner Datei mehr zuordnen.
  final List<Segment> segments;
  final List<TranscriptSentence> sentences;
  final Summary? summary;
}
