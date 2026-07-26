/// Übersetzt die whisper.cpp-JSON-Ausgabe in Domänen-Sätze (M3).
library;

/// Ein rohes Whisper-Segment vor der Domänen-Abbildung.
final class RawWhisperSegment {
  const RawWhisperSegment({
    required this.text,
    required this.fromMs,
    required this.toMs,
    required this.confidence,
  });

  final String text;
  final int fromMs;
  final int toMs;

  /// Mittlere Token-Wahrscheinlichkeit (Sonder-Token ausgenommen).
  final double confidence;
}

/// Sonder-Token wie `[_BEG_]` tragen keine inhaltliche Sicherheit.
bool _isSpecialToken(String text) =>
    text.startsWith('[_') || text.trim().startsWith('<|');

List<RawWhisperSegment> parseWhisperJson(Map<String, dynamic> json) {
  final raw = json['transcription'];
  if (raw is! List) return const [];

  final out = <RawWhisperSegment>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final offsets = entry['offsets'];
    final text = (entry['text'] as String? ?? '').trim();
    if (offsets is! Map || text.isEmpty) continue;

    final segFrom = (offsets['from'] as num?)?.toInt() ?? 0;
    final segTo = (offsets['to'] as num?)?.toInt() ?? segFrom;

    // Confidence = Mittel der Token-Wahrscheinlichkeiten dieses Segments.
    // Zugleich die präzisen Satzgrenzen bestimmen (siehe unten).
    var sum = 0.0;
    var count = 0;
    int? firstTokenFrom;
    int? lastTokenTo;

    final tokens = entry['tokens'];
    if (tokens is List) {
      for (final t in tokens) {
        if (t is! Map) continue;
        final tText = t['text'] as String? ?? '';
        final p = (t['p'] as num?)?.toDouble();
        if (p == null || _isSpecialToken(tText)) continue;
        sum += p;
        count++;

        final tOff = t['offsets'];
        if (tOff is Map) {
          final tFrom = (tOff['from'] as num?)?.toInt();
          final tTo = (tOff['to'] as num?)?.toInt();
          if (tFrom != null) firstTokenFrom ??= tFrom;
          if (tTo != null && tTo > 0) lastTokenTo = tTo;
        }
      }
    }
    final confidence = count == 0 ? 0.0 : sum / count;

    // Der Segment-Rahmen beginnt an echtem Audio messbar **vor** dem ersten
    // gesprochenen Token (gemessen bis 230 ms). Für den Sprung zur Audiostelle
    // ist der erste echte Token die genauere Marke — sonst landet der Klick
    // systematisch zu früh. Auf den Segment-Rahmen begrenzt, damit ein
    // fehlerhafter Token-Zeitstempel nie aus dem Segment herausführt.
    final from = (firstTokenFrom ?? segFrom).clamp(segFrom, segTo);
    final to = (lastTokenTo ?? segTo).clamp(from, segTo);

    out.add(RawWhisperSegment(
      text: text,
      fromMs: from,
      toMs: to,
      confidence: confidence.clamp(0.0, 1.0),
    ));
  }
  return out;
}
