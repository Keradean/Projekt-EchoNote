/// EchoNote AI-Engine (Zusammenfassung) — M0-Stub. Echte llama.cpp-Anbindung
/// (7B, temp 0, erzwungenes Source-Grounding) folgt in M6.
library;

import 'package:echonote_domain/echonote_domain.dart';

final class StubSummaryEngine implements SummaryEngine {
  const StubSummaryEngine();

  @override
  Future<Result<Summary>> summarize(SummarizeRequest req) async => Err(
        const AppError(
          code: ErrorCodes.modelNotLoaded,
          userMessage: 'Zusammenfassung ist in M0 noch nicht verfügbar.',
        ),
      );
}
