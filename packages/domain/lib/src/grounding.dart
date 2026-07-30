/// Grounding-Tor für Zusammenfassungen (M6).
///
/// Setzt durch, dass **jede** Aussage einer Zusammenfassung auf konkrete
/// Transkriptsätze zurückführbar ist. Ein Prompt ist eine Bitte, keine Garantie —
/// diese Prüfung läuft **nach** der Modellausgabe und ist der Ort, an dem
/// unbelegte Aussagen tatsächlich verschwinden.
///
/// Siehe `docs/architecture/M6-grounding-konzept.md`.
library;

import '../echonote_domain.dart';

// ===========================================================================
// Offenlegung der Prüftiefe
// ===========================================================================

/// Was „belegt" in v1 **tatsächlich** heißt.
///
/// Die Deckungsprüfung vergleicht Wortlaut, nicht Bedeutung: Eine Aussage, die
/// mit denselben Wörtern das Gegenteil behauptet (eingefügtes „nicht"), käme
/// durch. Diese Lücke gehört **ins Produkt**, nicht nur in die Architekturdoku —
/// die Oberfläche darf nicht mehr Sicherheit versprechen, als das Tor liefert.
/// Semantische Prüfung (NLI) ist v2.
abstract final class GroundingDisclosure {
  static const text =
      'Belegt heißt: Der Wortlaut ist durch die zitierten Sätze gedeckt — '
      'der Sinn wurde nicht geprüft.';
}

// ===========================================================================
// Ergebnis-Typen
// ===========================================================================

/// Warum eine Aussage verworfen wurde.
enum RejectionReason {
  /// Verweist auf einen Satz, den es nicht gibt.
  invalidReference,

  /// Enthält eine Zahl/ein Datum, das in den zitierten Sätzen nicht vorkommt.
  /// Der klassische Halluzinationsfall (Spike A: erfundener Abgabetermin).
  unsupportedFact,

  /// Zu wenig Wortdeckung durch die zitierten Sätze.
  insufficientCoverage,
}

/// Rohausgabe des Modells vor der Prüfung.
final class RawClaim {
  const RawClaim({required this.text, required this.sourceNumbers});

  final String text;

  /// 1-basierte Satznummern, wie sie im Prompt vergeben wurden.
  final List<int> sourceNumbers;
}

/// Eine geprüfte, belegte Aussage.
final class GroundedClaim {
  const GroundedClaim({
    required this.text,
    required this.sources,
    required this.isUncertain,
  });

  final String text;

  /// Die belegenden Sätze — tragen `audio_ref` und Zeitstempel für den Sprung.
  final List<TranscriptSentence> sources;

  /// Geerbt: Zitiert die Aussage einen unsicheren Satz, ist sie selbst unsicher.
  /// Der Beleg existiert, er ist nur unzuverlässig.
  final bool isUncertain;

  int get startMs =>
      sources.map((s) => s.startMs).reduce((a, b) => a < b ? a : b);
}

/// Eine verworfene Aussage — bleibt einsehbar, damit Verwerfen nicht heimlich ist.
final class RejectedClaim {
  const RejectedClaim({
    required this.text,
    required this.reason,
    this.offendingToken,
  });

  final String text;
  final RejectionReason reason;

  /// Das konkrete Token, das die Prüfung auslöste (z. B. das erfundene Datum).
  final String? offendingToken;
}

/// Ein Abschnitt der Aufnahme, der **nicht** in die Zusammenfassung eingegangen ist.
///
/// Das Gegenstück zur Halluzination: nicht Erfundenes, das drinsteht, sondern
/// Belegtes, das fehlt. Beides ist eine falsche Zusage — „alles Gezeigte ist
/// belegt" bleibt wahr, „das ist die Vorlesung" wäre falsch. Deshalb trägt der
/// Typ die betroffenen Satznummern mit: Der Nutzer soll nachlesen können, *was*
/// fehlt, statt nur zu erfahren, *dass* etwas fehlt.
final class UnprocessedSection {
  const UnprocessedSection({
    required this.firstSentenceNumber,
    required this.lastSentenceNumber,
    required this.reason,
  });

  /// 1-basierte Nummern auf der Gesamtliste der Sätze.
  final int firstSentenceNumber;
  final int lastSentenceNumber;

  /// Warum der Abschnitt ausfiel (unbrauchbare oder abgeschnittene Ausgabe).
  final String reason;
}

/// Gesamtergebnis der Prüfung.
final class GroundingResult {
  const GroundingResult({
    required this.accepted,
    required this.rejected,
    required this.summaryRejected,
  });

  final List<GroundedClaim> accepted;
  final List<RejectedClaim> rejected;

  /// true = die Zusammenfassung als Ganzes ist unbrauchbar (zu viel verworfen).
  final bool summaryRejected;

  int get total => accepted.length + rejected.length;

  double get rejectionRate => total == 0 ? 0 : rejected.length / total;

  /// Muss mit dem Ergebnis angezeigt werden — siehe [GroundingDisclosure].
  String get disclosure => GroundingDisclosure.text;
}

// ===========================================================================
// Das Tor
// ===========================================================================

/// Prüft Modellaussagen gegen ihre Quellsätze.
final class GroundingGate {
  const GroundingGate({
    this.coverageThreshold = 0.6,
    this.maxRejectionRate = 0.3,
    this.coverageWindow = 1,
  });

  /// Mindestanteil der Inhaltswörter einer Aussage, der in den zitierten Sätzen
  /// vorkommen muss.
  final double coverageThreshold;

  /// Nachbarsätze, die bei der **Wortdeckung** (3b) mitzählen.
  ///
  /// Gesprochene Sprache verteilt einen Gedanken über mehrere Sätze; eine
  /// zusammenfassende Aussage greift Wörter aus dem unmittelbaren Umfeld auf,
  /// auch wenn das Modell nicht jeden Satz einzeln zitiert hat.
  ///
  /// **Gilt ausschließlich für 3b, niemals für die Fakten-Sperre 3a.** Würde das
  /// Fenster auch dort greifen, könnte eine erfundene Zahl als „belegt" gelten,
  /// nur weil sie zufällig im Nachbarsatz steht — genau die Hintertür, die das
  /// Tor verhindern soll. Klein halten (±1, höchstens ±2).
  final int coverageWindow;

  /// Ab dieser Verwerfungsquote gilt die ganze Zusammenfassung als unbrauchbar.
  /// Ein stark gefiltertes Restartefakt sähe vollständig aus, wäre es aber nicht.
  final double maxRejectionRate;

  GroundingResult verify({
    required List<RawClaim> claims,
    required List<TranscriptSentence> sentences,
  }) {
    final accepted = <GroundedClaim>[];
    final rejected = <RejectedClaim>[];

    for (final claim in claims) {
      // --- Schicht 2: Verweise müssen existieren ---
      final sources = <TranscriptSentence>[];
      var badReference = false;
      for (final n in claim.sourceNumbers) {
        if (n < 1 || n > sentences.length) {
          badReference = true;
          break;
        }
        sources.add(sentences[n - 1]);
      }
      if (badReference || sources.isEmpty) {
        rejected.add(RejectedClaim(
          text: claim.text,
          reason: RejectionReason.invalidReference,
        ));
        continue;
      }

      // Schicht 3a prüft NUR die zitierten Sätze — hier kein Fenster.
      final citedText = sources.map((s) => s.text).join(' ');

      // Schicht 3b darf zusätzlich das unmittelbare Umfeld heranziehen.
      final windowText = _windowText(claim.sourceNumbers, sentences);

      // --- Schicht 3a: harte Sperre auf Zahlen und Daten ---
      final unsupported = _firstUnsupportedFact(claim.text, citedText);
      if (unsupported != null) {
        rejected.add(RejectedClaim(
          text: claim.text,
          reason: RejectionReason.unsupportedFact,
          offendingToken: unsupported,
        ));
        continue;
      }

      // --- Schicht 3b: weiche Wortdeckung (mit Umfeld) ---
      if (_coverage(claim.text, windowText) < coverageThreshold) {
        rejected.add(RejectedClaim(
          text: claim.text,
          reason: RejectionReason.insufficientCoverage,
        ));
        continue;
      }

      accepted.add(GroundedClaim(
        text: claim.text,
        sources: sources,
        isUncertain: sources.any((s) => s.isUncertain),
      ));
    }

    final total = accepted.length + rejected.length;
    final rate = total == 0 ? 0.0 : rejected.length / total;

    return GroundingResult(
      accepted: accepted,
      rejected: rejected,
      // Nichts Belegtes übrig ist ebenso unbrauchbar wie eine hohe Quote.
      summaryRejected: total > 0 && (rate > maxRejectionRate || accepted.isEmpty),
    );
  }

  // -------------------------------------------------------------------------
  // Fakten-Prüfung
  // -------------------------------------------------------------------------

  /// Liefert das erste Fakten-Token der Aussage, das die Quellen nicht decken.
  ///
  /// Geprüft werden **Zahlen und Datumsangaben** — die Klasse, in der erfundene
  /// Fakten fast immer auftreten und die sich deterministisch prüfen lässt.
  /// Eigennamen bleiben bewusst außen vor: Deutsch schreibt **alle** Substantive
  /// groß, „großgeschrieben = Eigenname" trüge hier nicht. Sie werden von der
  /// Wortdeckung (3b) und dem unabhängigen Gesamttranskript-Abgleich (V1) erfasst.
  String? _firstUnsupportedFact(String claim, String source) {
    final sourceLower = source.toLowerCase();

    for (final number in _numbers(claim)) {
      if (_sourceHasNumber(number, sourceLower)) continue;
      return number;
    }
    for (final month in _months) {
      if (claim.toLowerCase().contains(month) &&
          !sourceLower.contains(month)) {
        return month;
      }
    }
    return null;
  }

  Iterable<String> _numbers(String text) =>
      RegExp(r'\d+').allMatches(text).map((m) => m.group(0)!);

  /// Akzeptiert die Ziffernform **und** das ausgeschriebene deutsche Zahlwort —
  /// Whisper schreibt Zahlen mal so, mal so („20" vs. „zwanzig").
  bool _sourceHasNumber(String number, String sourceLower) {
    if (RegExp('(?<!\\d)${RegExp.escape(number)}(?!\\d)').hasMatch(sourceLower)) {
      return true;
    }
    final word = _numberWords[number];
    return word != null && sourceLower.contains(word);
  }

  static const _numberWords = <String, String>{
    '0': 'null', '1': 'ein', '2': 'zwei', '3': 'drei', '4': 'vier',
    '5': 'fünf', '6': 'sechs', '7': 'sieben', '8': 'acht', '9': 'neun',
    '10': 'zehn', '11': 'elf', '12': 'zwölf', '13': 'dreizehn',
    '14': 'vierzehn', '15': 'fünfzehn', '16': 'sechzehn', '17': 'siebzehn',
    '18': 'achtzehn', '19': 'neunzehn', '20': 'zwanzig', '30': 'dreißig',
    '40': 'vierzig', '50': 'fünfzig', '60': 'sechzig', '100': 'hundert',
  };

  static const _months = <String>[
    'januar', 'februar', 'märz', 'april', 'mai', 'juni',
    'juli', 'august', 'september', 'oktober', 'november', 'dezember',
  ];

  // -------------------------------------------------------------------------
  // Wortdeckung
  // -------------------------------------------------------------------------

  /// Text der zitierten Sätze **plus Umfeld** — nur für die Wortdeckung (3b).
  String _windowText(List<int> numbers, List<TranscriptSentence> sentences) {
    final indices = <int>{};
    for (final n in numbers) {
      for (var d = -coverageWindow; d <= coverageWindow; d++) {
        final i = n - 1 + d;
        if (i >= 0 && i < sentences.length) indices.add(i);
      }
    }
    final ordered = indices.toList()..sort();
    return ordered.map((i) => sentences[i].text).join(' ');
  }

  /// Anteil der Inhaltswörter der Aussage, die in den Quellen vorkommen.
  ///
  /// Vergleicht flexionstolerant über einen Wortstamm-Präfix, weil Deutsch
  /// dekliniert („Prozesse" ↔ „Prozess").
  double _coverage(String claim, String source) {
    final claimWords = _contentWords(claim);
    if (claimWords.isEmpty) return 1;

    final sourceStems = _contentWords(source).map(_stem).toSet();
    final covered =
        claimWords.where((w) => sourceStems.contains(_stem(w))).length;
    return covered / claimWords.length;
  }

  List<String> _contentWords(String text) => text
      .toLowerCase()
      .split(RegExp(r'[^a-zA-Zäöüß0-9]+'))
      .where((w) => w.length > 2 && !_stopwords.contains(w))
      .toList();

  String _stem(String word) => word.length <= 5 ? word : word.substring(0, 5);

  static const _stopwords = <String>{
    'der', 'die', 'das', 'den', 'dem', 'des', 'ein', 'eine', 'einen', 'einem',
    'eines', 'und', 'oder', 'aber', 'ist', 'sind', 'war', 'waren', 'wird',
    'werden', 'wurde', 'hat', 'haben', 'hatte', 'für', 'mit', 'von', 'vom',
    'auf', 'aus', 'bei', 'nach', 'über', 'unter', 'durch', 'gegen', 'ohne',
    'dass', 'wenn', 'als', 'wie', 'auch', 'noch', 'nur', 'sich', 'nicht',
    'man', 'kann', 'muss', 'soll', 'wir', 'sie', 'ihr', 'ihre', 'sein',
  };
}
