/// Retrieval für den belegten Chat: von der Frage zu den Sätzen, die sie
/// beantworten könnten (`docs/architecture/RAG-CHAT-KONZEPT.md`, Abschnitt 1).
///
/// **Hier entscheidet sich, was der Chat überhaupt belegen kann.** Das
/// Grounding-Tor prüft später nur noch gegen die Sätze, die dieser Schritt
/// gefunden hat — was hier nicht auftaucht, existiert für die Antwort nicht.
/// Das ist keine Schwäche des Tors, sondern eine Eigenschaft von RAG, und der
/// Chat muss sie zugeben können statt sie zu überspielen.
///
/// Gearbeitet wird mit den **vorhandenen** FTS5-Indizes aus M5 (Wortsuche +
/// Trigram für Komposita). Das hat eine bekannte Grenze: Wer nach Bedeutung
/// fragt und nicht nach Wortlaut, findet nichts. Deshalb zählt
/// [RetrievalResult.terms] mit, wonach tatsächlich gesucht wurde — ohne diese
/// Angabe ist ein „nichts gefunden" nicht von einem Fehler zu unterscheiden.
library;

import 'package:echonote_common/echonote_common.dart';

import '../echonote_domain.dart' show TranscriptSentence, TranscriptRepository;

/// Was das Retrieval zu einer Frage gefunden hat.
final class RetrievalResult {
  const RetrievalResult({
    required this.passages,
    required this.hits,
    required this.terms,
  });

  /// Die Sätze für den Prompt: Treffer **und** ihre Nachbarn, zeitlich sortiert
  /// und ohne Dubletten. Die Nachbarn helfen dem Modell beim Verstehen; für die
  /// Belegprüfung zählen sie nur, wenn das Modell sie auch zitiert.
  final List<TranscriptSentence> passages;

  /// Die echten Treffer — ohne die Nachbarn. Für die Diagnose: „12 Sätze
  /// gefunden, davon 4 echte Treffer" sagt mehr als eine nackte Zahl.
  final List<SentenceId> hits;

  /// Wonach gesucht wurde. Diagnose und Ehrlichkeit: Findet der Chat nichts,
  /// gehört diese Liste in die Antwort, damit man sieht, ob die Frage nur
  /// anders formuliert war.
  final List<String> terms;

  bool get isEmpty => passages.isEmpty;
}

/// Zerlegt die Frage in Suchbegriffe.
///
/// Bewusst **ohne Modell**: Ein Embedding-Schritt wäre hier der naheliegende
/// Griff, kostet aber ein weiteres Modell und eine zweite Indexpflege
/// (Kap. 11 schließt das für v1 aus). Stattdessen die Inhaltswörter der Frage —
/// die Trigram-Suche aus M5 fängt Flexion und Komposita ohnehin ab
/// („Philosoph" findet „Philosophen" und „Philosophinnen").
///
/// Die Stoppwortliste ist klein und deutsch. Sie muss nicht vollständig sein:
/// Ein durchgerutschtes Füllwort erzeugt Treffer, die die Rangfolge kaum
/// verschiebt — ein fehlendes Inhaltswort dagegen kostet die Antwort.
List<String> extractSearchTerms(String question, {int maxTerms = 8}) {
  final words = RegExp(r'[\wÄÖÜäöüß]+')
      .allMatches(question)
      .map((m) => m.group(0)!)
      .where((w) => w.length >= 4)
      .map((w) => w.toLowerCase())
      .where((w) => !_stopwords.contains(w))
      .toList();

  // Reihenfolge erhalten, Dubletten raus: Die ersten Inhaltswörter einer Frage
  // tragen meist das Thema.
  final seen = <String>{};
  final terms = <String>[];
  for (final w in words) {
    if (seen.add(w)) terms.add(w);
    if (terms.length >= maxTerms) break;
  }
  return terms;
}

final class TranscriptRetrieval {
  const TranscriptRetrieval({
    required this.transcripts,
    this.maxHits = 12,
    this.neighboursBefore = 1,
    this.neighboursAfter = 4,
    this.maxSentences = 40,
  });

  final TranscriptRepository transcripts;

  /// Wie viele echte Treffer weiterverfolgt werden.
  final int maxHits;

  /// Nachbarsätze **vor** einem Treffer.
  final int neighboursBefore;

  /// Nachbarsätze **nach** einem Treffer — bewusst mehr als davor.
  ///
  /// Gemessen an echtem Vorlesungsmaterial: Die Suchbegriffe stehen dort, wo
  /// ein Thema **benannt** wird („nennen Sie drei mittelalterliche
  /// Philosophen"); die **Antworten** folgen in den Sätzen danach und enthalten
  /// die Begriffe nicht mehr. Ein symmetrisches Fenster verschenkt genau das.
  final int neighboursAfter;

  /// Obergrenze für den Prompt. Bei 4096 Token Kontext passen rund 30–60 Sätze
  /// neben Frage und Anweisung (siehe Konzept, Abschnitt 1.5).
  final int maxSentences;

  /// Sucht die Sätze **einer Aufnahme**, die zur Frage passen könnten.
  ///
  /// Der Geltungsbereich ist bewusst eine Aufnahme: Die FTS-Indizes kennen kein
  /// Projekt (die Suche ist global, siehe M11c), und die Nachbarschaft eines
  /// Satzes ergibt nur innerhalb **einer** Aufnahme Sinn.
  Future<Result<RetrievalResult>> forQuestion({
    required String question,
    required RecordingId recording,
  }) async {
    final terms = extractSearchTerms(question);
    if (terms.isEmpty) {
      return Ok(RetrievalResult(passages: const [], hits: const [], terms: terms));
    }

    final loaded = await transcripts.byRecording(recording);
    if (loaded case Err(:final error)) return Err(error);
    final sentences = loaded.valueOrNull!;
    if (sentences.isEmpty) {
      return Ok(RetrievalResult(passages: const [], hits: const [], terms: terms));
    }

    final positionOf = <String, int>{
      for (var i = 0; i < sentences.length; i++) sentences[i].id.value: i,
    };

    // Je Satz zählen, wie viele **verschiedene** Begriffe ihn treffen. Ein Satz,
    // der zwei Begriffe der Frage enthält, ist relevanter als einer mit einem —
    // unabhängig davon, wie gut der einzelne Treffer rankt.
    final scores = <String, int>{};
    for (final term in terms) {
      final hits = await transcripts.search(term);
      if (hits case Err(:final error)) return Err(error);
      final seen = <String>{};
      for (final h in hits.valueOrNull!) {
        final key = h.sentenceId.value;
        // Global gesucht, hier auf die Aufnahme eingegrenzt.
        if (!positionOf.containsKey(key)) continue;
        if (!seen.add(key)) continue;
        scores[key] = (scores[key] ?? 0) + 1;
      }
    }
    if (scores.isEmpty) {
      return Ok(RetrievalResult(passages: const [], hits: const [], terms: terms));
    }

    final ranked = scores.keys.toList()
      ..sort((a, b) {
        final d = scores[b]!.compareTo(scores[a]!);
        // Gleichstand: der frühere Satz zuerst — die Reihenfolge im Gespräch
        // ist eine sinnvollere Ordnung als eine zufällige.
        return d != 0 ? d : positionOf[a]!.compareTo(positionOf[b]!);
      });
    final best = ranked.take(maxHits).toList();

    // Treffer um ihre Nachbarn erweitern, dann zeitlich ordnen.
    final picked = <int>{};
    for (final key in best) {
      final i = positionOf[key]!;
      for (var k = i - neighboursBefore; k <= i + neighboursAfter; k++) {
        if (k >= 0 && k < sentences.length) picked.add(k);
      }
    }
    final ordered = picked.toList()..sort();
    final passages = [
      for (final i in ordered.take(maxSentences)) sentences[i],
    ];

    return Ok(RetrievalResult(
      passages: passages,
      hits: [for (final key in best) SentenceId(key)],
      terms: terms,
    ));
  }
}

/// Deutsche Füllwörter ab vier Zeichen — kürzere fallen ohnehin durch das
/// Längenraster.
const _stopwords = <String>{
  'aber', 'alle', 'allem', 'allen', 'aller', 'alles', 'also', 'andere',
  'anderen', 'auch', 'auf', 'aus', 'bald', 'beim', 'bereits', 'bevor', 'bin',
  'bist', 'bitte', 'dann', 'darf', 'dass', 'dein', 'deine', 'dem', 'den',
  'denen', 'denn', 'der', 'deren', 'des', 'dessen', 'dich', 'diese', 'diesem',
  'diesen', 'dieser', 'dieses', 'doch', 'dort', 'durch', 'eigentlich', 'eine',
  'einem', 'einen', 'einer', 'eines', 'einfach', 'etwa', 'etwas', 'euch',
  'euer', 'fuer', 'für', 'ganz', 'gegen', 'gehabt', 'geht', 'gemacht',
  'gesagt', 'gewesen', 'gibt', 'habe', 'haben', 'hast', 'hatte', 'hatten',
  'heute', 'hier', 'hinter', 'ihre', 'ihrem', 'ihren', 'ihrer', 'ihres',
  'immer', 'jede', 'jedem', 'jeden', 'jeder', 'jedes', 'jene', 'kann',
  'kannst', 'koennen', 'können', 'machen', 'mehr', 'mein', 'meine', 'mich',
  'muss', 'müssen', 'nach', 'nicht', 'noch', 'nur', 'oder', 'ohne', 'schon',
  'sehr', 'sein', 'seine', 'seinem', 'seinen', 'seiner', 'sich', 'sind',
  'soll', 'sollen', 'sondern', 'über', 'ueber', 'und', 'unter', 'viel',
  'viele', 'vom', 'von', 'vor', 'waere', 'wann', 'war', 'waren', 'warum',
  'was', 'weil', 'welche', 'welchem', 'welchen', 'welcher', 'welches', 'wenn',
  'werde', 'werden', 'wer', 'wie', 'wieder', 'wird', 'wirklich', 'wo',
  'wollen', 'worden', 'wurde', 'wurden', 'zwischen',
};
