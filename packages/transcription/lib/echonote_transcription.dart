/// EchoNote Transcription (M3): whisper.cpp mit Anti-Halluzinations-Guardrails.
///
/// Siehe `docs/architecture/11-ki-pipeline.md` und `12-qualitaetskontrolle.md`.
library;

export 'src/repetition_guard.dart';
export 'src/transcription_engine.dart';
export 'src/transcription_queue.dart';
export 'src/whisper_json.dart';
export 'src/runtime_probe.dart';
export 'src/whisper_runner.dart';

import 'package:echonote_domain/echonote_domain.dart';

/// Platzhalter aus M0 — bleibt für DI-Fallback/Tests erhalten.
final class StubTranscriptionEngine implements TranscriptionEngine {
  const StubTranscriptionEngine();

  @override
  Stream<TranscriptSentence> transcribe(TranscribeRequest req) =>
      const Stream<TranscriptSentence>.empty();
}
