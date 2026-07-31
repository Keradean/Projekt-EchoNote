/// Zahlen zur Transkription einer Aufnahme (Punkt 3).
///
/// Warum das ein eigenes Lesemodell ist und nicht ein paar Werte aus dem
/// letzten Lauf: Die interessanten Fragen betreffen den **Bestand**, nicht den
/// Vorgang. „Wie viel meiner Aufnahme ist überhaupt als Sprache angekommen?"
/// muss auch Tage später und nach einem Neustart beantwortbar sein — also aus
/// der Datenbank, nicht aus dem Gedächtnis der laufenden Sitzung.
///
/// Anlass ist eine Messung, keine Vermutung: An derselben leisen Datei lieferte
/// whisper.cpp mit VAD 4 Fragmente und ohne VAD 17 vollständige Sätze
/// (`docs/BEFUND-transkript-anzeige.md`). Von außen war das nicht von „da war
/// eben wenig" zu unterscheiden. Diese Anzeige macht den Unterschied sichtbar —
/// **sie justiert nichts.** Das Nachziehen der VAD-Schwelle ist ein eigener
/// Schritt und muss beide Fehlerrichtungen messen: weggefiltertes Flüstern
/// *und* Phantomtext auf Stille (M3).
library;

import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'di.dart';

final class TranscriptionDiagnosis {
  const TranscriptionDiagnosis({
    required this.segments,
    required this.transcribed,
    required this.pending,
    required this.inProgress,
    required this.failed,
    required this.withoutSpeech,
    required this.audioMs,
    required this.speechMs,
    required this.sentences,
    required this.uncertain,
    required this.attempts,
    required this.models,
  });

  /// Segmente insgesamt — das, was in die Transkription hineinging.
  final int segments;

  /// Fertig verarbeitet — einschließlich der Folgezustände (`qualityChecked`,
  /// `indexed`). Für die Frage „ist das durchgelaufen?" sind sie dasselbe.
  final int transcribed;
  final int pending;
  final int inProgress;

  /// Gescheitert: aufgegeben oder als fehlerhaft markiert.
  final int failed;

  /// Fertig transkribierte Segmente **ohne einen einzigen Satz**.
  ///
  /// Der stille Fall: erfolgreich verarbeitet, Ergebnis leer. Genau so sieht
  /// eine Aufnahme aus, die dem VAD zu leise war.
  final int withoutSpeech;

  /// Summe der Segmentlängen.
  final int audioMs;

  /// Summe der Satzspannen — was nach VAD und Schwellen übrig blieb.
  final int speechMs;

  final int sentences;
  final int uncertain;

  /// Summe der Fehlversuche über alle Segmente.
  final int attempts;

  /// Die tatsächlich benutzten Modelle, wie sie an den Sätzen stehen. Leer,
  /// solange nichts transkribiert wurde.
  final List<String> models;

  double get speechRatio => audioMs <= 0 ? 0 : speechMs / audioMs;

  bool get hasErrors => failed > 0 || attempts > 0;

  /// Auffällig wenig Sprache bei vorhandenem Audio.
  ///
  /// Die Grenze ist bewusst niedrig (ein Fünftel): Sie soll den Fall aus dem
  /// Befund treffen (rund ein Viertel blieb übrig, drei Viertel fielen weg),
  /// nicht jede Aufnahme mit Denkpausen anmerken. Sie ist eine **Anzeige**,
  /// kein Schwellwert, der irgendetwas steuert.
  bool get speechSuspiciouslyLow =>
      audioMs > 0 && transcribed > 0 && speechRatio < 0.2;
}

/// Rechnet die Diagnose aus dem, was in der Datenbank steht.
///
/// Als freie Funktion, damit sie ohne Datenbank und ohne Oberfläche prüfbar
/// ist — die Zahlen sind die Aussage dieses Panels, sie müssen stimmen.
TranscriptionDiagnosis diagnose({
  required List<Segment> segments,
  required List<TranscriptSentence> sentences,
}) {
  final bySegment = <String, int>{};
  var speechMs = 0;
  for (final s in sentences) {
    bySegment[s.segmentId.value] = (bySegment[s.segmentId.value] ?? 0) + 1;
    speechMs += s.endMs - s.startMs;
  }

  var transcribed = 0;
  var pending = 0;
  var inProgress = 0;
  var failed = 0;
  var withoutSpeech = 0;
  var audioMs = 0;
  var attempts = 0;

  for (final seg in segments) {
    audioMs += seg.endMs - seg.startMs;
    attempts += seg.transcriptionAttempts;
    switch (seg.transcriptionStatus) {
      case TranscriptionStatus.transcribed:
      case TranscriptionStatus.qualityChecked:
      case TranscriptionStatus.indexed:
        transcribed++;
        if ((bySegment[seg.id.value] ?? 0) == 0) withoutSpeech++;
      case TranscriptionStatus.pending:
        pending++;
      case TranscriptionStatus.inProgress:
        inProgress++;
      case TranscriptionStatus.failed:
      case TranscriptionStatus.deadLetter:
        failed++;
    }
  }

  return TranscriptionDiagnosis(
    segments: segments.length,
    transcribed: transcribed,
    pending: pending,
    inProgress: inProgress,
    failed: failed,
    withoutSpeech: withoutSpeech,
    audioMs: audioMs,
    speechMs: speechMs,
    sentences: sentences.length,
    uncertain: sentences.where((s) => s.isUncertain).length,
    attempts: attempts,
    models: {
      for (final s in sentences)
        if (s.model.isNotEmpty) s.model,
    }.toList()
      ..sort(),
  );
}

final transcriptionDiagnosisProvider = FutureProvider.autoDispose
    .family<TranscriptionDiagnosis, RecordingId>((ref, id) async {
  // Bewusst über denselben Provider wie die Anzeige: Nach einem Lauf frischt
  // ihn der Controller mit auf, die Diagnose kann also nicht hinter dem
  // Transkript herhinken.
  final data = await ref.watch(transcriptProvider(id).future);
  final segments = await ref.watch(segmentRepositoryProvider).byRecording(id);

  return diagnose(
    segments: segments.fold((s) => s, (_) => const <Segment>[]),
    sentences: data.sentences,
  );
});
