/// EchoNote AI-Engine (M6): belegte Zusammenfassung mit erzwungenem Grounding.
///
/// Siehe `docs/architecture/M6-grounding-konzept.md`.
library;

export 'src/chunking.dart';
export 'src/claim_protocol.dart';
export 'src/grounded_chat_engine.dart';
export 'src/grounded_summarizer.dart';
export 'src/grounded_summary_engine.dart';
export 'src/llama_runner.dart';

import 'package:echonote_domain/echonote_domain.dart';

/// Platzhalter aus M0 — bleibt für DI-Fallback/Tests erhalten.
final class StubSummaryEngine implements SummaryEngine {
  const StubSummaryEngine();

  @override
  Future<Result<Summary>> summarize(SummarizeRequest req) async => Err(
        const AppError(
          code: ErrorCodes.modelNotLoaded,
          userMessage: 'Zusammenfassung ist noch nicht verfügbar.',
        ),
      );
}
