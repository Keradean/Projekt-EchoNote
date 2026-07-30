/// Der Domain-Vertrag `SummaryEngine` als echte Implementierung (M7).
library;

import 'package:echonote_domain/echonote_domain.dart';

import 'grounded_summarizer.dart';

/// Führt den Zusammenfassungslauf für eine Aufnahme aus und **speichert** das
/// Ergebnis samt Belegen.
///
/// Bis M6 lief die Zusammenfassung an diesem Vertrag vorbei: Die Oberfläche
/// sprach direkt mit dem [GroundedSummarizer], weil der damalige `Summary`-Typ
/// nur Fließtext trug und die Belege verloren hätte. Seit die Belege durch den
/// Vertrag tragen, ist dieser Umweg unnötig — und der Export bekommt genau das
/// Artefakt, das auch die Oberfläche zeigt, statt einer zweiten Fassung davon.
///
/// Das Speichern gehört bewusst hierher: Ein Lauf kostet auf dem FLOOR Minuten.
/// Ginge das Ergebnis beim Schließen des Fensters verloren, wäre es faktisch
/// nicht exportierbar.
final class GroundedSummaryEngine implements SummaryEngine {
  GroundedSummaryEngine({
    required this.transcripts,
    required this.summaries,
    required this.summarizer,
    this.modelLabel = 'qwen2.5-7b-instruct-q4',
    DateTime Function()? now,
    String Function()? newId,
  })  : _now = now ?? DateTime.now,
        _newId = newId ??
            (() => 'sum-${DateTime.now().microsecondsSinceEpoch}');

  final TranscriptRepository transcripts;
  final SummaryRepository summaries;
  final GroundedSummarizer summarizer;
  final String modelLabel;

  final DateTime Function() _now;
  final String Function() _newId;

  @override
  Future<Result<Summary>> summarize(SummarizeRequest req) async {
    final loaded = await transcripts.byRecording(req.recordingId);
    if (loaded case Err(:final error)) return Err(error);
    final sentences = loaded.valueOrNull!;

    if (sentences.isEmpty) {
      return const Err(AppError(
        code: ErrorCodes.notFound,
        userMessage: 'Für diese Aufnahme gibt es noch kein Transkript.',
      ));
    }

    final SummaryRun run;
    try {
      run = await summarizer.summarize(sentences);
    } catch (e) {
      return Err(AppError(
        code: ErrorCodes.modelNotLoaded,
        userMessage: 'Die Zusammenfassung konnte nicht erzeugt werden.',
        details: '$e',
      ));
    }

    // Abgelehnt heißt abgelehnt: Ein zu großer Teil der Aussagen ließ sich
    // nicht belegen. Das Ergebnis wird **nicht** gespeichert — sonst läge ein
    // Artefakt in der Datenbank, das später jemand exportiert, ohne die
    // Ablehnung noch zu kennen.
    if (run.result.summaryRejected) {
      return Err(AppError(
        code: ErrorCodes.notGrounded,
        userMessage: '${(run.result.rejectionRate * 100).round()} % der Aussagen '
            'ließen sich nicht am Transkript belegen — die Zusammenfassung wurde '
            'verworfen.',
      ));
    }

    final summary = Summary(
      id: SummaryId(_newId()),
      recordingId: req.recordingId,
      createdAt: _now(),
      result: run.result,
      gaps: run.unprocessedSections,
      level: req.level,
      model: modelLabel,
    );

    final saved = await summaries.upsert(summary);
    if (saved case Err(:final error)) return Err(error);
    return Ok(summary);
  }
}
