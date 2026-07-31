/// Persistente Transkriptions-Warteschlange (M3, Kap. 04/13).
///
/// Crash-Sicherheit eine Ebene über M2: Die Aufnahme sichert die *Audiodaten*,
/// diese Queue sichert den *Verarbeitungsfortschritt*. Ein Segment, das beim
/// Prozesstod mitten in der Transkription stand, darf weder verloren gehen noch
/// beim Neustart doppelt einlaufen.
library;

import 'dart:async';

import 'package:echonote_domain/echonote_domain.dart';

/// Was aus **einem** Segment wurde — die Rohzahlen für das Diagnose-Panel.
///
/// Die entscheidende Zahl ist nicht, wie viele Segmente durchliefen, sondern
/// **wie viel Audio als Sprache übrig blieb**: Ein Segment mit 300 s Länge und
/// 12 s erkannter Sprache ist formal erfolgreich transkribiert und inhaltlich
/// fast leer. Genau dieser Fall trat beim ersten echten Gebrauch auf (leise
/// Aufnahme, VAD verwarf rund drei Viertel) und war von außen nicht zu sehen —
/// deshalb wird er hier gemessen und nicht geschätzt.
final class SegmentRunDiagnosis {
  const SegmentRunDiagnosis({
    required this.segmentId,
    required this.recordingId,
    required this.audioMs,
    required this.speechMs,
    required this.sentences,
    this.error,
  });

  final SegmentId segmentId;
  final RecordingId recordingId;

  /// Länge des Segments, wie es hineinging.
  final int audioMs;

  /// Summe der Satzspannen — was nach VAD und Schwellen herauskam.
  final int speechMs;

  final int sentences;

  /// Fehlertext, falls das Segment nicht durchlief. Nur für die Diagnose.
  final String? error;

  bool get ok => error == null;

  /// Anteil erkannter Sprache an der Segmentlänge (0…1).
  double get speechRatio => audioMs <= 0 ? 0 : speechMs / audioMs;
}

/// Ergebnis eines Queue-Durchlaufs.
final class QueueRunResult {
  const QueueRunResult({
    required this.reclaimed,
    required this.transcribed,
    required this.failed,
    required this.deadLettered,
    this.processed = const [],
  });

  /// Beim Start zurückgeholte, verwaiste `inProgress`-Segmente.
  final int reclaimed;
  final int transcribed;
  final int failed;
  final int deadLettered;

  /// Je verarbeitetem Segment eine Zeile — in Bearbeitungsreihenfolge.
  final List<SegmentRunDiagnosis> processed;

  /// **Alle** Aufnahmen, die dieser Lauf angefasst hat.
  ///
  /// `drain()` arbeitet global, nicht je Aufnahme. Wer nur die gerade geöffnete
  /// Aufnahme auffrischt, lässt die übrigen Transkripte bis zum Neustart
  /// unsichtbar — genau das ist beim ersten echten Gebrauch passiert.
  /// Absichtlich **jedes** verarbeitete Segment, nicht nur die erfolgreichen:
  /// Auch ein Fehlversuch ändert den Segmentzustand, den die Oberfläche zeigt.
  List<RecordingId> get affectedRecordings {
    final seen = <String>{};
    return [
      for (final d in processed)
        if (seen.add(d.recordingId.value)) d.recordingId,
    ];
  }

  int get audioMs => processed.fold(0, (sum, d) => sum + d.audioMs);
  int get speechMs => processed.fold(0, (sum, d) => sum + d.speechMs);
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
    final diagnosis = <SegmentRunDiagnosis>[];

    for (final segment in todo) {
      final outcome = await _processOne(segment, diagnosis);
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
      processed: diagnosis,
    );
  }

  Future<_Outcome> _processOne(
    Segment segment,
    List<SegmentRunDiagnosis> diagnosis,
  ) async {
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
      if (written.isErr) {
        return _fail(segment, diagnosis, 'Sätze nicht speicherbar');
      }

      await segments.upsert(segment.copyWith(
        transcriptionStatus: TranscriptionStatus.transcribed,
      ));
      diagnosis.add(SegmentRunDiagnosis(
        segmentId: segment.id,
        recordingId: segment.recordingId,
        audioMs: segment.endMs - segment.startMs,
        speechMs: sentences.fold(0, (sum, s) => sum + (s.endMs - s.startMs)),
        sentences: sentences.length,
      ));
      return _Outcome.ok;
    } catch (e) {
      // Der Fehler wurde bisher verschluckt: Ein Whisper-Abbruch war von außen
      // nicht von "hat nichts gefunden" zu unterscheiden.
      return _fail(segment, diagnosis, '$e');
    }
  }

  Future<_Outcome> _fail(
    Segment segment,
    List<SegmentRunDiagnosis> diagnosis,
    String error,
  ) async {
    diagnosis.add(SegmentRunDiagnosis(
      segmentId: segment.id,
      recordingId: segment.recordingId,
      audioMs: segment.endMs - segment.startMs,
      speechMs: 0,
      sentences: 0,
      error: error,
    ));
    return _retry(segment);
  }

  Future<_Outcome> _retry(Segment segment) async {
    final attempts = segment.transcriptionAttempts + 1;

    if (attempts >= maxAttempts) {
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
