/// EchoNote Transcription-Engine — M0-Stub. Echte whisper.cpp-Anbindung
/// (large-v3-turbo, CPU, ASR-Guardrails) folgt in M3.
library;

import 'package:echonote_domain/echonote_domain.dart';

final class StubTranscriptionEngine implements TranscriptionEngine {
  const StubTranscriptionEngine();

  @override
  Stream<TranscriptSentence> transcribe(TranscribeRequest req) =>
      const Stream<TranscriptSentence>.empty();
}
