/// Persistente Transkriptions-Warteschlange (M3, Kap. 04/13).
///
/// Crash-Sicherheit eine Ebene über M2: Die Aufnahme sichert die *Audiodaten*,
/// diese Queue sichert den *Verarbeitungsfortschritt*. Ein Segment, das beim
/// Prozesstod mitten in der Transkription stand, darf weder verloren gehen noch
/// beim Neustart doppelt einlaufen.
library;

import 'dart:async';

import 'package:echonote_domain/echonote_domain.dart';

/// Ergebnis eines Queue-Durchlaufs.
final class QueueRunResult {
  const QueueRunResult({
    required this.reclaimed,
    required this.transcribed,
    required this.failed,
    required this.deadLettered,
  });

  /// Beim Start zurückgeholte, verwaiste `inProgress`-Segmente.
  final int reclaimed;
  final int transcribed;
  final int failed;
  final int deadLettered;
}

final class TranscriptionQueue {
  TranscriptionQueue({
    required this.engine,
    required this.segments,
    required this.transcripts,
    this.maxAttempts = 3,
    this.baseBackoff = const Duration(seconds: 2),
    this.language = 'de',
    this.vad = true,
    Future<void> Function(Duration)? sleep,
  }) : _sleep = sleep ?? Future<void>.delayed;

  final TranscriptionEngine engine;
  final SegmentRepository segments;
  final TranscriptRepository transcripts;
  final int maxAttempts;
  final Duration baseBackoff;
  final String language;
  final bool vad;
  final Future<void> Function(Duration) _sleep;

  /// Holt verwaiste Jobs zurück. **Beim Start aufzurufen, bevor gearbeitet wird.**
  ///
  /// v1 ist eine Einzelinstanz: Ein vorgefundenes `inProgress` gehört zwangsläufig
  /// zu einem Prozess, den es nicht mehr gibt. (Bei künftigem Mehrprozessbetrieb
  /// müsste hier ein Lease/Heartbeat statt der Pauschalannahme stehen.)
  Future<int> reclaimOrphaned() async =>
      (await segments.reclaimOrphaned()).fold((n) => n, (_) => 0);

  /// Arbeitet alle offenen Segmente ab (sequenziell — ein Whisper zur Zeit).
  Future<QueueRunResult> drain() async {
    final reclaimed = await reclaimOrphaned();

    var transcribed = 0;
    var failed = 0;
    var dead = 0;

    final pendingResult = await segments.pending();
    final todo = pendingResult.fold((list) => list, (_) => <Segment>[]);

    for (final segment in todo) {
      final outcome = await _processOne(segment);
      switch (outcome) {
        case _Outcome.ok:
          transcribed++;
        case _Outcome.retryable:
          failed++;
        case _Outcome.dead:
          dead++;
      }
    }

    return QueueRunResult(
      reclaimed: reclaimed,
      transcribed: transcribed,
      failed: failed,
      deadLettered: dead,
    );
  }

  Future<_Outcome> _processOne(Segment segment) async {
    // Sichtbar als "in Arbeit" — genau dieser Zustand wird nach einem Absturz
    // beim nächsten Start zurückgeholt.
    await segments.upsert(
      segment.copyWith(transcriptionStatus: TranscriptionStatus.inProgress),
    );

    try {
      final sentences = await engine
          .transcribe(TranscribeRequest(
            segmentPath: segment.filePath,
            segmentId: segment.id,
            recordingId: segment.recordingId,
            segmentStartMs: segment.startMs,
            language: language,
            vad: vad,
          ))
          .toList();

      // Atomar ersetzen statt anhängen: Ein vorheriger, abgestürzter Lauf kann
      // Teilsätze hinterlassen haben. Satz-IDs sind deterministisch abgeleitet,
      // dadurch entstehen auch bei Wiederholung keine Duplikate.
      final written =
          await transcripts.replaceSegmentSentences(segment.id, sentences);
      if (written.isErr) return _fail(segment, retryable: true);

      await segments.upsert(segment.copyWith(
        transcriptionStatus: TranscriptionStatus.transcribed,
      ));
      return _Outcome.ok;
    } catch (_) {
      return _fail(segment, retryable: true);
    }
  }

  Future<_Outcome> _fail(Segment segment, {required bool retryable}) async {
    final attempts = segment.transcriptionAttempts + 1;

    if (!retryable || attempts >= maxAttempts) {
      await segments.upsert(segment.copyWith(
        transcriptionStatus: TranscriptionStatus.deadLetter,
        transcriptionAttempts: attempts,
      ));
      return _Outcome.dead;
    }

    await segments.upsert(segment.copyWith(
      transcriptionStatus: TranscriptionStatus.pending,
      transcriptionAttempts: attempts,
    ));
    // Exponentielles Backoff; der Zähler liegt in der DB und überlebt Neustarts.
    await _sleep(baseBackoff * (1 << (attempts - 1)));
    return _Outcome.retryable;
  }
}

enum _Outcome { ok, retryable, dead }
