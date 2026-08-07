/// Der belegte Chat — Retrieval, Grammatikzwang, M6-Verifikationstor.
///
/// **Nichts davon ist neu erfunden.** Die Grammatik (`chatGrammar`) macht eine
/// Aussage ohne Quellenangabe syntaktisch unmöglich, und das Tor aus M6
/// (`GroundingGate`) prüft anschließend gegen genau die Sätze, die das Modell
/// gesehen hat. Neu sind nur zwei Dinge: welche Sätze das sind (Retrieval statt
/// ganzes Transkript) und wie mit „nichts" umgegangen wird.
library;

import 'package:echonote_domain/echonote_domain.dart';

import 'claim_protocol.dart';
import 'llama_runner.dart';

final class GroundedChatEngine implements ChatEngine {
  const GroundedChatEngine({
    required this.retrieval,
    required this.runner,
    this.gate = const GroundingGate(
      // **Null, nicht eins.** In M6 zählen Nachbarsätze zur Wortdeckung mit,
      // weil dort eine zusammenhängende Passage vorliegt. Hier ist die
      // Satzliste eine Aneinanderreihung *disjunkter* Fundstellen: Satz 17 aus
      // Minute 3 kann direkt neben Satz 402 aus Minute 40 stehen. Ein Fenster
      // würde Wörter aus einem thematisch fremden Satz als Deckung anrechnen —
      // genau die Hintertür, gegen die das Tor gebaut ist.
      coverageWindow: 0,
    ),
    this.maxTokens = 400,
  });

  final TranscriptRetrieval retrieval;
  final LlamaRunner runner;
  final GroundingGate gate;
  final int maxTokens;

  @override
  Future<Result<ChatAnswer>> ask({
    required String question,
    required RecordingId recording,
  }) async {
    final found = await retrieval.forQuestion(
      question: question,
      recording: recording,
    );
    if (found case Err(:final error)) return Err(error);
    final passages = found.valueOrNull!;

    // --- Fall 1: die Suche fand nichts ---
    //
    // Das Modell wird **gar nicht erst gestartet**. Auf dem FLOOR spart das
    // Minuten, und es gibt nichts zu belegen: Ohne Fundstellen könnte jede
    // Aussage nur erfunden sein.
    if (passages.isEmpty) {
      return Ok(ChatAnswer(
        outcome: ChatOutcome.noHits,
        question: question,
        terms: passages.terms,
      ));
    }

    final raw = await runner.run(
      prompt: buildChatPrompt(question: question, passages: passages.passages),
      grammar: chatGrammar,
      maxTokens: maxTokens,
    );

    // Die Nummern der Modellausgabe sind fundstellen-lokal (1…k) und beziehen
    // sich auf `passages.passages` — genau diese Liste geht deshalb ins Tor.
    final parsed = parseChatClaims(raw);

    // Unbrauchbare Ausgabe ist ein **Fehler** und darf nicht als „steht nicht
    // in den Aufnahmen" durchgehen: Das eine ist ein Defekt, das andere eine
    // Aussage über den Inhalt. Wer beides vermischt, verschweigt Defekte.
    if (parsed.failed && parsed.claims.isEmpty) {
      return Err(AppError(
        code: ErrorCodes.decodeFailed,
        userMessage: 'Die Antwort des Sprachmodells war nicht lesbar. '
            'Bitte noch einmal versuchen.',
        retryable: true,
        details: parsed.failureReason,
      ));
    }

    final verified = gate.verify(
      claims: parsed.claims,
      sentences: passages.passages,
    );

    // --- Fall 2: Fundstellen ja, belegte Aussage nein ---
    //
    // Zwei Wege führen hierher, und sie bedeuten dasselbe für den Nutzer:
    // Das Modell hat von sich aus nichts behauptet (leere Liste — von der
    // Grammatik ausdrücklich erlaubt), oder es hat behauptet und das Tor hat
    // verworfen. Die verworfenen Aussagen bleiben in `result` einsehbar.
    final outcome = verified.accepted.isEmpty
        ? ChatOutcome.notGrounded
        : ChatOutcome.answered;

    return Ok(ChatAnswer(
      outcome: outcome,
      question: question,
      terms: passages.terms,
      result: verified,
      passages: passages.passages.length,
      hits: passages.hits.length,
    ));
  }
}
