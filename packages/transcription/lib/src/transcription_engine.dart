/// Transkriptions-Engine (M3) — erfüllt den Domain-Vertrag `TranscriptionEngine`.
library;

import 'package:echonote_domain/echonote_domain.dart';

import 'repetition_guard.dart';
import 'whisper_json.dart';
import 'whisper_runner.dart';

/// whisper.cpp-basierte Transkription mit Anti-Halluzinations-Guardrails.
///
/// Ablauf je Segment: VAD/Schwellen (im Runner) → JSON → Confidence aus
/// Token-Wahrscheinlichkeiten → Wiederholungsschleifen abschneiden →
/// Unsicherheitsmarkierung per [ConfidencePolicy] → Sätze mit `audio_ref`.
final class WhisperTranscriptionEngine implements TranscriptionEngine {
  const WhisperTranscriptionEngine({
    required this.runner,
    this.policy = const ConfidencePolicy(),
    this.modelLabel = 'whisper-large-v3-turbo',
  });

  final WhisperRunner runner;
  final ConfidencePolicy policy;
  final String modelLabel;

  @override
  Stream<TranscriptSentence> transcribe(TranscribeRequest req) async* {
    final json = await runner.run(
      audioPath: req.segmentPath,
      language: req.language,
      vad: req.vad,
    );

    final parsed = parseWhisperJson(json);
    final guarded = cutRepetitionLoops(parsed);

    final segmentId = req.segmentId ?? const SegmentId('');
    final recordingId = req.recordingId ?? const RecordingId('');

    var i = 0;
    for (final s in guarded.segments) {
      // Zeiten sind segment-relativ → auf die Gesamtzeitachse heben.
      final startMs = req.segmentStartMs + s.fromMs;
      final endMs = req.segmentStartMs + s.toMs;

      yield TranscriptSentence(
        id: SentenceId('${segmentId.value}_${i++}'),
        recordingId: recordingId,
        segmentId: segmentId,
        text: s.text,
        startMs: startMs,
        endMs: endMs,
        confidence: s.confidence,
        audioRef: AudioRef(segmentId: segmentId, offsetMs: s.fromMs),
        isUncertain: policy.isUncertain(s.confidence),
        model: modelLabel,
      );
    }
  }
}
