/// Zerlegung langer Transkripte und Rückabbildung der Quellenverweise (M6b).
///
/// Ein 90-min-Transkript passt nicht in 4096 Token — die Zusammenfassung entsteht
/// deshalb chunkweise. Damit entsteht **die** Fehlerquelle dieses Schritts: Das
/// Modell nummeriert die Sätze **chunk-lokal** (1…k), die Belege müssen aber auf
/// die **globalen** Sätze des Gesamttranskripts zeigen.
///
/// Ein vergessenes Mapping ergibt einen formal gültigen Beleg, der auf den
/// falschen Satz zeigt — derselbe Fehlertyp wie ein Off-by-Segment beim
/// Audio-Sprung (M4): nichts stürzt ab, es stimmt nur nicht mehr.
library;

import 'package:echonote_domain/echonote_domain.dart';

/// Ein Abschnitt des Transkripts samt seiner Position im Ganzen.
final class TranscriptChunk {
  const TranscriptChunk({
    required this.sentences,
    required this.globalStartIndex,
  });

  final List<TranscriptSentence> sentences;

  /// 0-basierter Index des ersten Satzes im **Gesamttranskript**.
  final int globalStartIndex;

  /// Rechnet eine chunk-lokale Satznummer (1-basiert) auf die globale
  /// Satznummer (1-basiert) um, wie sie das Grounding-Tor erwartet.
  int toGlobalNumber(int localNumber) => globalStartIndex + localNumber;

  bool containsLocalNumber(int localNumber) =>
      localNumber >= 1 && localNumber <= sentences.length;
}

/// Zerlegt ein Transkript in kontextverträgliche Abschnitte.
final class TranscriptChunker {
  const TranscriptChunker({this.maxCharsPerChunk = 6000});

  /// Zeichenbudget je Abschnitt. Grober Richtwert: Deutsch ≈ 4 Zeichen/Token,
  /// 6000 Zeichen ≈ 1500 Token — der Rest des 4096er-Kontexts bleibt für
  /// Anweisung und Ausgabe.
  final int maxCharsPerChunk;

  List<TranscriptChunk> split(List<TranscriptSentence> sentences) {
    if (sentences.isEmpty) return const [];

    final chunks = <TranscriptChunk>[];
    var current = <TranscriptSentence>[];
    var startIndex = 0;
    var chars = 0;

    for (var i = 0; i < sentences.length; i++) {
      final s = sentences[i];
      // Ein einzelner überlanger Satz bekommt seinen eigenen Abschnitt, statt
      // die Grenze zu sprengen oder ihn stillschweigend zu verlieren.
      final cost = s.text.length + 8; // + Nummerierung
      if (current.isNotEmpty && chars + cost > maxCharsPerChunk) {
        chunks.add(TranscriptChunk(
          sentences: List.of(current),
          globalStartIndex: startIndex,
        ));
        current = <TranscriptSentence>[];
        startIndex = i;
        chars = 0;
      }
      current.add(s);
      chars += cost;
    }
    if (current.isNotEmpty) {
      chunks.add(TranscriptChunk(
        sentences: current,
        globalStartIndex: startIndex,
      ));
    }
    return chunks;
  }
}

/// Übersetzt chunk-lokale Verweise einer Modellausgabe in globale.
///
/// Verweise außerhalb des Abschnitts werden **verworfen statt umgerechnet** —
/// eine Nummer, die es im Abschnitt nicht gab, ist keine Quelle, sondern ein
/// Fehlgriff des Modells. Bleibt danach keine Quelle übrig, geht die Aussage mit
/// leerer Quellenliste weiter und scheitert regulär am Grounding-Tor.
List<RawClaim> mapClaimsToGlobal(
  List<RawClaim> localClaims,
  TranscriptChunk chunk,
) =>
    [
      for (final claim in localClaims)
        RawClaim(
          text: claim.text,
          sourceNumbers: [
            for (final n in claim.sourceNumbers)
              if (chunk.containsLocalNumber(n)) chunk.toGlobalNumber(n),
          ],
        ),
    ];
