/// Belegte Zusammenfassung über Map-Reduce (M6b).
library;

import 'package:echonote_domain/echonote_domain.dart';

import 'chunking.dart';
import 'claim_protocol.dart';
import 'llama_runner.dart';

/// Was ein einzelner Abschnitt beigetragen hat.
///
/// Trägt die **globalen** Satznummern der angenommenen Aussagen. Damit lässt sich
/// prüfen, dass ein Beleg aus Abschnitt 3 auch wirklich in dessen Bereich liegt —
/// ohne diese Angabe bliebe ein Off-by-Chunk unsichtbar, weil ein falsch
/// aufgelöster Verweis genauso „gültig" aussieht.
final class ChunkContribution {
  const ChunkContribution({
    required this.chunkIndex,
    required this.globalFirstNumber,
    required this.globalLastNumber,
    required this.accepted,
    required this.rejected,
    required this.resolvedSourceNumbers,
    this.failureReason,
  });

  final int chunkIndex;

  /// 1-basierte globale Nummer des ersten/letzten Satzes dieses Abschnitts.
  final int globalFirstNumber;
  final int globalLastNumber;

  final int accepted;
  final int rejected;

  /// Global aufgelöste Quellennummern der angenommenen Aussagen.
  final List<int> resolvedSourceNumbers;

  /// null = verarbeitet. Sonst der Grund, warum dieser Abschnitt **nicht**
  /// verarbeitet werden konnte — sein Inhalt fehlt in der Zusammenfassung.
  final String? failureReason;

  /// Der Abschnitt hat Aussagen geliefert (ggf. nur teilweise).
  bool get processed => accepted > 0 || rejected > 0;

  /// true, wenn alle Belege im eigenen Abschnitt liegen (so muss es sein).
  bool get sourcesWithinChunk => resolvedSourceNumbers
      .every((n) => n >= globalFirstNumber && n <= globalLastNumber);
}

/// Ergebnis eines vollständigen Zusammenfassungslaufs, inklusive Kennzahlen.
///
/// Map- und Reduce-Quote werden **getrennt** ausgewiesen: Eine hohe Reduce-Quote
/// bedeutet nicht „das Tor arbeitet gut", sondern „die Verdichtung erfindet und
/// das Tor dünnt nur aus" — dann gehört der Reduce-Schritt nachgebessert, nicht
/// abgehakt.
final class SummaryRun {
  const SummaryRun({
    required this.result,
    required this.chunkCount,
    required this.mapClaimsTotal,
    required this.mapAccepted,
    required this.mapRejected,
    required this.reduceClaimsTotal,
    required this.reduceAccepted,
    required this.reduceRejected,
    this.usedMapFallback = false,
    this.contributions = const [],
  });

  /// Das geprüfte Endergebnis (bereits durch das Tor gelaufen).
  final GroundingResult result;

  final int chunkCount;

  /// Map-Phase: vom Modell erzeugt / angenommen / verworfen.
  final int mapClaimsTotal;
  final int mapAccepted;
  final int mapRejected;

  /// Reduce-Phase: dieselben Zahlen für die Verdichtung.
  final int reduceClaimsTotal;
  final int reduceAccepted;
  final int reduceRejected;

  /// true = die Verdichtung fiel in sich zusammen; ausgeliefert wurde das
  /// geprüfte Map-Zwischenergebnis. Die Reduce-Kennzahlen darüber beziffern
  /// trotzdem, was das Tor tatsächlich vorfand.
  final bool usedMapFallback;

  final List<ChunkContribution> contributions;

  double get mapRejectionRate =>
      mapClaimsTotal == 0 ? 0 : mapRejected / mapClaimsTotal;

  double get reduceRejectionRate =>
      reduceClaimsTotal == 0 ? 0 : reduceRejected / reduceClaimsTotal;

  /// true, wenn jeder Beleg im Abschnitt seiner Aussage liegt.
  bool get allSourcesWithinOwnChunk =>
      contributions.every((c) => c.sourcesWithinChunk);

  /// Abschnitte, deren Modellausgabe unbrauchbar war. Ihr Inhalt fehlt.
  List<ChunkContribution> get failedChunks =>
      contributions.where((c) => c.failureReason != null).toList();

  /// **Muss angezeigt werden.** Die Zusammenfassung deckt nicht die ganze
  /// Aufnahme ab: „alles Gezeigte ist belegt" bleibt wahr, „das ist die
  /// Vorlesung" wäre falsch.
  bool get isIncomplete => failedChunks.isNotEmpty;

  /// Die Fehlstellen in der Form, die die Oberfläche anzeigt.
  ///
  /// Die Erkennung des stillen Verlusts wäre wertlos, wenn ihr Ergebnis im
  /// Datenmodell endete: Der Verlust wäre dann nur vom Parsing in die Anzeige
  /// verschoben. Deshalb reicht `SummaryRun` sie in einem Domain-Typ weiter,
  /// statt die Oberfläche auf die Map-Reduce-Interna schauen zu lassen.
  List<UnprocessedSection> get unprocessedSections => [
        for (final c in failedChunks)
          UnprocessedSection(
            firstSentenceNumber: c.globalFirstNumber,
            lastSentenceNumber: c.globalLastNumber,
            reason: c.failureReason!,
          ),
      ];
}

/// Erzeugt eine Zusammenfassung, in der jede Aussage belegt ist.
///
/// Ablauf: Transkript in Abschnitte → je Abschnitt Aussagen erzeugen →
/// **chunk-lokale Verweise auf globale umrechnen** → Grounding-Tor →
/// geprüfte Aussagen verdichten → **erneut durch dasselbe Tor**.
///
/// Der Reduce-Schritt ist bewusst nicht privilegiert: Er erzeugt aus geprüften
/// Aussagen neue, verdichtete — das ist Modellausgabe wie jede andere. Ohne die
/// zweite Prüfung wäre er die Stelle, an der Unbelegtes doch noch eindringt.
final class GroundedSummarizer {
  const GroundedSummarizer({
    required this.runner,
    this.gate = const GroundingGate(),
    this.chunker = const TranscriptChunker(),
    this.modelLabel = 'qwen2.5-7b-instruct-q4',
    this.maxTokensPerChunk = 3000,
  });

  final LlamaRunner runner;
  final GroundingGate gate;
  final TranscriptChunker chunker;
  final String modelLabel;

  /// Ausgabebudget je Modelllauf.
  final int maxTokensPerChunk;

  Future<SummaryRun> summarize(List<TranscriptSentence> sentences) async {
    final chunks = chunker.split(sentences);
    if (chunks.isEmpty) {
      return const SummaryRun(
        result: GroundingResult(
            accepted: [], rejected: [], summaryRejected: false),
        chunkCount: 0,
        mapClaimsTotal: 0,
        mapAccepted: 0,
        mapRejected: 0,
        reduceClaimsTotal: 0,
        reduceAccepted: 0,
        reduceRejected: 0,
      );
    }

    // --- Map: je Abschnitt Aussagen erzeugen und sofort prüfen ---
    final acceptedFromChunks = <GroundedClaim>[];
    final globalNumbers = <int>[];
    final contributions = <ChunkContribution>[];
    var mapTotal = 0;
    var mapRejected = 0;

    for (var ci = 0; ci < chunks.length; ci++) {
      final chunk = chunks[ci];
      final output = await runner.run(
        prompt: buildChunkPrompt(chunk.sentences),
        grammar: claimGrammar,
        // Reichlich bemessen: Ein Abschnitt kann über zehn Aussagen ergeben,
        // und eine abgeschnittene Ausgabe kostet den ganzen Abschnitt. Das
        // Budget allein genügt allerdings nicht — ohne die Fehlererkennung
        // oben träfe der stille Verlust den nächsten langen Abschnitt wieder.
        maxTokens: maxTokensPerChunk,
      );
      final parsed = parseClaimsResult(output);
      if (parsed.failed && parsed.claims.isEmpty) {
        // Nicht stillschweigend als „0 Aussagen" durchwinken — der Abschnitt
        // geht als unverarbeitet in die Bilanz ein.
        contributions.add(ChunkContribution(
          chunkIndex: ci,
          globalFirstNumber: chunk.globalStartIndex + 1,
          globalLastNumber: chunk.globalStartIndex + chunk.sentences.length,
          accepted: 0,
          rejected: 0,
          resolvedSourceNumbers: const [],
          failureReason: parsed.failureReason,
        ));
        continue;
      }
      final local = parsed.claims;
      mapTotal += local.length;
      // Teilweise gerettete Abschnitte liefern Aussagen UND bleiben als
      // unvollständig gekennzeichnet.
      final partialReason = parsed.failed ? parsed.failureReason : null;

      // Punkt 2: Verweise auf die globale Zeitachse heben, BEVOR geprüft wird.
      final global = mapClaimsToGlobal(local, chunk);

      final verified = gate.verify(claims: global, sentences: sentences);
      acceptedFromChunks.addAll(verified.accepted);
      mapRejected += verified.rejected.length;

      // Für den Reduce-Prompt: die globale Nummer der ersten Quelle je Aussage.
      final resolved = <int>[];
      for (final claim in verified.accepted) {
        final n = sentences.indexOf(claim.sources.first) + 1;
        globalNumbers.add(n);
        resolved.add(n);
      }

      contributions.add(ChunkContribution(
        chunkIndex: ci,
        globalFirstNumber: chunk.globalStartIndex + 1,
        globalLastNumber: chunk.globalStartIndex + chunk.sentences.length,
        accepted: verified.accepted.length,
        rejected: verified.rejected.length,
        resolvedSourceNumbers: resolved,
        failureReason: partialReason,
      ));
    }

    if (acceptedFromChunks.isEmpty) {
      return SummaryRun(
        result: const GroundingResult(
            accepted: [], rejected: [], summaryRejected: true),
        chunkCount: chunks.length,
        mapClaimsTotal: mapTotal,
        mapAccepted: 0,
        mapRejected: mapRejected,
        reduceClaimsTotal: 0,
        reduceAccepted: 0,
        reduceRejected: 0,
        contributions: contributions,
      );
    }

    // Ein einzelner Abschnitt braucht keine Verdichtung — das erspart einen
    // zweiten Modelllauf und damit eine zusätzliche Halluzinationsfläche.
    if (chunks.length == 1) {
      return SummaryRun(
        result: GroundingResult(
          accepted: acceptedFromChunks,
          rejected: const [],
          summaryRejected: false,
        ),
        chunkCount: 1,
        mapClaimsTotal: mapTotal,
        mapAccepted: acceptedFromChunks.length,
        mapRejected: mapRejected,
        reduceClaimsTotal: 0,
        reduceAccepted: 0,
        reduceRejected: 0,
        contributions: contributions,
      );
    }

    // --- Reduce: verdichten … ---
    final reduceOutput = await runner.run(
      prompt: buildReducePrompt(acceptedFromChunks, globalNumbers),
      grammar: claimGrammar,
      maxTokens: maxTokensPerChunk,
    );
    final reduced = parseClaimsResult(reduceOutput).claims;

    // … und ERNEUT durch dasselbe Tor. Keine Ausnahme für die Verdichtung.
    final finalResult = gate.verify(claims: reduced, sentences: sentences);

    // Verdichten **darf** die Anzahl senken — das ist sein Zweck. Zurückfallen
    // soll nur, wenn die Verdichtung in sich zusammenfällt: Beobachtet am echten
    // Lauf gingen 5 belegte Aussagen hinein und 1 kam heraus. Kriterium ist
    // deshalb „deutlich schlechter", nicht „weniger": weniger als die Hälfte
    // erhalten, oder die Verwerfungsquote der Verdichtung über der Schwelle.
    // Maßstab ist, ob die Verdichtung **erfindet** — nicht, wie stark sie kürzt.
    // Ein früherer Schwellenwert auf die erhaltene Menge feuerte falsch: 23
    // Aussagen zu 7 zu verdichten ist genau der Zweck des Schritts, wurde aber
    // als „zusammengefallen" gewertet. Zurückgefallen wird daher nur bei hoher
    // Verwerfungsquote (das Modell erfindet) oder bei extremem Einbruch.
    final reduceInvents = reduced.isNotEmpty &&
        finalResult.rejected.length / reduced.length > gate.maxRejectionRate;
    final reduceCollapsed = acceptedFromChunks.length >= 5 &&
        finalResult.accepted.length < 3;

    if (finalResult.accepted.isEmpty || reduceInvents || reduceCollapsed) {
      return SummaryRun(
        result: GroundingResult(
          accepted: acceptedFromChunks,
          rejected: finalResult.rejected,
          summaryRejected: false,
        ),
        chunkCount: chunks.length,
        mapClaimsTotal: mapTotal,
        mapAccepted: acceptedFromChunks.length,
        mapRejected: mapRejected,
        reduceClaimsTotal: reduced.length,
        // Was das TOR tat, nicht was der Rückfall daraus machte — sonst wäre die
        // Reduce-Quote geschönt bzw. unverständlich.
        reduceAccepted: finalResult.accepted.length,
        reduceRejected: finalResult.rejected.length,
        usedMapFallback: true,
        contributions: contributions,
      );
    }

    return SummaryRun(
      result: finalResult,
      chunkCount: chunks.length,
      mapClaimsTotal: mapTotal,
      mapAccepted: acceptedFromChunks.length,
      mapRejected: mapRejected,
      reduceClaimsTotal: reduced.length,
      reduceAccepted: finalResult.accepted.length,
      reduceRejected: finalResult.rejected.length,
      contributions: contributions,
    );
  }
}
