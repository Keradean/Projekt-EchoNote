/// Der belegte Chat: eine Frage, eine belegte Antwort — oder ein ehrliches
/// Nein (`docs/architecture/RAG-CHAT-KONZEPT.md`).
///
/// **Warum es zwei verschiedene Neins gibt.** Ein Chat, der auf jede
/// unbeantwortbare Frage dasselbe sagt, ist für den Nutzer eine Sackgasse. Die
/// beiden Fälle haben aber völlig verschiedene Ursachen und verlangen
/// verschiedene Reaktionen:
///
/// - [ChatOutcome.noHits] — die **Suche** hat nichts gefunden. Das heißt nicht,
///   dass es nicht besprochen wurde: Die Volltextsuche findet Wortlaut, nicht
///   Bedeutung (gemessen: „Wie viel Geld?" findet „ein Euro" nicht). Richtige
///   Reaktion: *„Zu diesen Begriffen nichts gefunden — versuch es mit anderen
///   Worten."* Dazu gehören die tatsächlich gesuchten Begriffe, sonst rät der
///   Nutzer ins Blaue.
/// - [ChatOutcome.notGrounded] — es **gab** Fundstellen, aber keine Aussage des
///   Modells hielt der Prüfung stand. Das ist das echte *„steht so nicht in den
///   Aufnahmen"* — und der Fall, in dem ein gewöhnlicher Chat halluzinieren
///   würde.
///
/// Die beiden zu verwechseln wäre kein Schönheitsfehler: Fall 1 heißt „such
/// anders", Fall 2 heißt „gibt es wirklich nicht".
library;

import 'package:echonote_common/echonote_common.dart';

import 'grounding.dart';

enum ChatOutcome {
  /// Mindestens eine Aussage hat die Prüfung bestanden.
  answered,

  /// Die Suche fand keine Fundstelle — das Modell wurde gar nicht erst
  /// gestartet. Auf dem FLOOR spart das Minuten und ist zugleich die
  /// ehrlichste Reaktion: Es gibt nichts zu belegen.
  noHits,

  /// Fundstellen ja, belegte Aussage nein.
  notGrounded,
}

final class ChatAnswer {
  const ChatAnswer({
    required this.outcome,
    required this.question,
    required this.terms,
    this.result = const GroundingResult(
      accepted: [],
      rejected: [],
      summaryRejected: false,
    ),
    this.passages = 0,
    this.hits = 0,
  });

  final ChatOutcome outcome;
  final String question;

  /// Wonach gesucht wurde. Gehört bei [ChatOutcome.noHits] in die Antwort:
  /// Ohne diese Liste kann der Nutzer nicht erkennen, dass er nur andere Worte
  /// braucht.
  final List<String> terms;

  /// Die geprüften Aussagen — angenommene **und** verworfene. Die verworfenen
  /// bleiben einsehbar, wie in M6: Wer wissen will, was das Modell behauptet
  /// hat und woran es scheiterte, soll das nachlesen können.
  final GroundingResult result;

  /// Wie viele Sätze im Prompt standen und wie viele davon echte Treffer waren
  /// — für das Diagnose-Panel.
  final int passages;
  final int hits;

  List<GroundedClaim> get claims => result.accepted;
  bool get hasAnswer => outcome == ChatOutcome.answered;
}

/// Beantwortet **eine** Frage zu **einer** Aufnahme.
///
/// Kein Gesprächsverlauf in v1: Eine Aussage, die sich auf eine frühere Antwort
/// stützt statt auf das Transkript, kann das Grounding-Tor nicht prüfen — es
/// vergleicht gegen Transkriptsätze, nicht gegen Modellausgaben.
abstract interface class ChatEngine {
  Future<Result<ChatAnswer>> ask({
    required String question,
    required RecordingId recording,
  });
}
