/// Erkennung von Whisper-Wiederholungsschleifen (M3, Kap. 12).
///
/// Belegt durch Spike B: das `small`-Modell erzeugte auf einer echten Vorlesung
/// „Er hat spätantige Errasen." vielfach hintereinander. Solche Schleifen sind
/// Halluzination, kein Inhalt — sie dürfen nicht als Transkript gespeichert werden.
library;

import 'whisper_json.dart';

/// Ergebnis der Schleifenprüfung.
final class RepetitionResult {
  const RepetitionResult({required this.segments, required this.loopsCut});

  /// Bereinigte Segmente; die erste Wiederholung bleibt erhalten und wird
  /// als unsicher markiert, alle weiteren werden entfernt.
  final List<RawWhisperSegment> segments;

  /// Anzahl entfernter Wiederholungen (für Logging/Diagnose).
  final int loopsCut;

  bool get hadLoop => loopsCut > 0;
}

String _normalize(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-zA-ZäöüßÄÖÜ0-9 ]'), '').trim();

/// Schneidet Wiederholungsschleifen ab.
///
/// [maxRepeats] = wie oft derselbe Satz hintereinander stehen darf, bevor er als
/// Schleife gilt (Standard 2: eine echte Doppelung ist noch plausibel, ab der
/// dritten identischen Wiederholung ist es eine Schleife).
RepetitionResult cutRepetitionLoops(
  List<RawWhisperSegment> input, {
  int maxRepeats = 2,
}) {
  if (input.isEmpty) return RepetitionResult(segments: input, loopsCut: 0);

  final out = <RawWhisperSegment>[];
  var cut = 0;
  String? lastKey;
  var runLength = 0;

  for (final seg in input) {
    final key = _normalize(seg.text);
    if (key.isEmpty) continue;

    if (key == lastKey) {
      runLength++;
    } else {
      lastKey = key;
      runLength = 1;
    }

    if (runLength > maxRepeats) {
      cut++;
      continue; // Schleifen-Wiederholung verwerfen
    }
    out.add(seg);
  }

  // Wurde geschnitten, ist die betroffene Passage unsicher: Confidence auf 0
  // setzen, damit die Quality-Stufe sie als [Unklare Passage] markiert.
  if (cut > 0 && out.isNotEmpty) {
    final lastKeyNorm = lastKey;
    for (var i = 0; i < out.length; i++) {
      if (_normalize(out[i].text) == lastKeyNorm) {
        out[i] = RawWhisperSegment(
          text: out[i].text,
          fromMs: out[i].fromMs,
          toMs: out[i].toMs,
          confidence: 0,
        );
      }
    }
  }

  return RepetitionResult(segments: out, loopsCut: cut);
}
