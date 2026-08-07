/// Prompt, Grammatik und Parsing des Aussagen-Protokolls (M6b).
library;

import 'dart:convert';

import 'package:echonote_domain/echonote_domain.dart';

/// Erzwingt die Ausgabestruktur: ein Objekt mit Aussagen, **jede** mit
/// mindestens einer Quellennummer. Freier Fließtext oder eine Aussage ohne
/// Quelle sind damit nicht erzeugbar.
/// Der Zeichensatz von `text` schließt **Steuerzeichen aus**, nicht nur
/// Anführungszeichen und Backslash: Ein roher Zeilenumbruch ist in einem
/// JSON-String ungültig. Ohne diesen Ausschluss erzeugte das Modell mehrzeilige
/// Textfelder — grammatikalisch erlaubt, aber nicht parsebar, wodurch ein ganzer
/// Abschnitt stillschweigend zu null Aussagen wurde.
/// Die **Obergrenze** von acht Aussagen je Lauf ist bewusst gesetzt, nicht
/// versehentlich: Ohne sie erzeugte das Modell bei großzügigem Token-Budget 74
/// Aussagen aus 44 Sätzen — eine Wiederholungsschleife, wie sie auch Whisper
/// zeigt (M3). Das Ergebnis war keine Zusammenfassung mehr, und der
/// Verdichtungsschritt erstickte anschließend am eigenen Kontext.
///
/// Die Untergrenze bleibt bei eins: Gibt ein Abschnitt wenig her, soll das
/// Modell wenig schreiben dürfen, statt aufzufüllen.
const claimGrammar = '''
root     ::= "{\\"aussagen\\":[" claims "]}"
claims   ::= claim ("," claim){0,7}
claim    ::= "{\\"text\\":\\"" text "\\",\\"quellen\\":[" nums "]}"
text     ::= [^"\\\\\\n\\r\\t]+
nums     ::= num ("," num){0,9}
num      ::= [1-9] [0-9]*
''';

/// Baut den Prompt für einen Transkript-Abschnitt.
///
/// Die Sätze werden **chunk-lokal** ab 1 nummeriert — das Modell sieht nur seinen
/// Abschnitt. Die Rückabbildung auf globale Nummern passiert danach im Code
/// (siehe `mapClaimsToGlobal`), nicht im Prompt: Man kann einem Modell nicht
/// zutrauen, mit einem Nummernversatz zu rechnen.
String buildChunkPrompt(List<TranscriptSentence> sentences) {
  final body = StringBuffer();
  for (var i = 0; i < sentences.length; i++) {
    body.writeln('[${i + 1}] ${sentences[i].text}');
  }
  return '''
Fasse den folgenden Vorlesungsabschnitt in kurzen Aussagen zusammen.
Jede Aussage MUSS im Feld "quellen" die Nummern der Saetze angeben, aus denen
sie stammt. Verwende ausschliesslich Informationen aus diesen Saetzen.
Erfinde nichts. Wenn etwas unklar bleibt, lass es weg.

WICHTIG: Das Feld "text" enthaelt NUR die Aussage selbst. Schreibe dort KEINE
Satznummern und keine Hinweise wie "(Saetze 4, 6)" — die Nummern gehoeren
ausschliesslich in "quellen".

WICHTIG: Nenne in "quellen" ALLE Saetze, die zu der Aussage beitragen, nicht
nur den ersten. Verteilt sich eine Aussage ueber mehrere aufeinanderfolgende
Saetze, gib sie alle an.

UMFANG: Decke den ganzen Abschnitt ab, nicht nur den Anfang. Richtwert: etwa
eine Aussage je fuenf bis acht Saetze. Erfinde dafuer aber NICHTS — gibt ein
Abschnitt weniger her, schreibe entsprechend weniger Aussagen. Lieber wenige
belegte Aussagen als aufgefuellte.

TRANSKRIPT:
$body''';
}

/// Baut den Prompt für die Verdichtung bereits geprüfter Aussagen.
///
/// Die Quellennummern sind hier bereits **global**; das Modell soll sie
/// übernehmen, nicht neu erfinden. Da auch dieser Schritt Modellausgabe erzeugt,
/// wird das Ergebnis erneut durch dasselbe Grounding-Tor geprüft.
String buildReducePrompt(List<GroundedClaim> claims, List<int> globalNumbers) {
  final body = StringBuffer();
  for (var i = 0; i < claims.length; i++) {
    // Die Quellennummer steht bewusst VOR dem Text und nicht als „(Quellen: n)"
    // dahinter: Das frühere Format führte dem Modell genau die Schreibweise vor,
    // die es dann in das Textfeld übernahm — die Ziffern galten anschließend als
    // unbelegte Fakten und die Verdichtung wurde vollständig verworfen.
    body.writeln('[${globalNumbers[i]}] ${claims[i].text}');
  }
  return '''
Verdichte die folgenden bereits geprueften Aussagen zu einer knappen
Zusammenfassung. Fasse Zusammengehoerendes zusammen und lass Wiederholungen weg.
Fuege KEINE neuen Informationen hinzu.

Die Zahl in eckigen Klammern vor jeder Aussage ist ihre Quellennummer.
Uebernimm sie im Feld "quellen". Das Feld "text" enthaelt NUR die Aussage —
KEINE Zahlen in Klammern, keine Hinweise wie "(Quellen: 12)".

AUSSAGEN:
$body''';
}

/// Entfernt Quellenverweise, die das Modell in den Aussagetext geschrieben hat.
///
/// Beobachtet an echter 7B-Ausgabe: „… nicht Renaissance **(Sätze 4, 6, 7, 8)**."
/// Solche Ziffern sind ein **Formatierungsartefakt**, keine Tatsachenbehauptung —
/// ungefiltert würde die Fakten-Sperre sie als unbelegte Zahlen werten und die
/// Aussage zu Unrecht verwerfen (im Real-Lauf die Hälfte der Map-Aussagen und
/// die gesamte Verdichtung).
///
/// Bewusst eng gefasst: Es werden **nur** Klammerausdrücke entfernt, die
/// ausdrücklich auf Sätze/Quellen verweisen. Zahlen im Fließtext („20
/// Millisekunden", „15. Mai") bleiben unangetastet und weiter prüfpflichtig.
String stripReferenceArtifacts(String text) => text
    .replaceAll(
      RegExp(
        r'[\(\[]\s*(S[äa]tze?|Quellen?|Vgl\.?|siehe)\s*:?\s*[\d]+(\s*[,;und&]+\s*\d+)*\s*[\)\]]',
        caseSensitive: false,
      ),
      '',
    )
    .replaceAll(RegExp(r'\s{2,}'), ' ')
    // `replaceAll` kennt keine Gruppenreferenzen — dafür `replaceAllMapped`.
    .replaceAllMapped(RegExp(r'\s+([.,;:!?])'), (m) => m.group(1)!)
    .trim();

/// Ergebnis des Parsens — trennt **kein Inhalt** von **Ausgabe unbrauchbar**.
///
/// Die Grammatik erzwingt mindestens eine Aussage. Eine leere Liste kann daher
/// keine ehrliche Antwort des Modells sein, sondern nur ein verlorenes Ergebnis
/// (abgeschnittene oder unparsbare Ausgabe). Würde beides gleich behandelt,
/// verschwände ein ganzer Abschnitt spurlos aus der Zusammenfassung: Sie sähe
/// vollständig aus, wäre es aber nicht — das Spiegelbild einer Halluzination.
final class ParsedClaims {
  const ParsedClaims.ok(this.claims) : failureReason = null;

  /// Teilweise gerettet: Es liegen Aussagen vor, der Abschnitt ist aber
  /// **nicht vollständig** verarbeitet — beides muss sichtbar bleiben.
  const ParsedClaims.partial(this.claims, this.failureReason);

  const ParsedClaims.failed(this.failureReason) : claims = const [];

  final List<RawClaim> claims;

  /// null = in Ordnung. Sonst der Grund, warum die Ausgabe unbrauchbar war.
  final String? failureReason;

  bool get failed => failureReason != null;
}

/// Liest die Modellausgabe. Toleriert Rauschen um das JSON herum (Banner,
/// Prompt-Echo); meldet unbrauchbare Ausgabe aber ausdrücklich als Fehler,
/// statt sie als „keine Aussagen" auszugeben.
ParsedClaims parseClaimsResult(String output) {
  final claims = parseClaims(output);
  if (claims.isNotEmpty) return ParsedClaims.ok(claims);

  if (!output.contains('{"aussagen"')) {
    return const ParsedClaims.failed('keine JSON-Ausgabe gefunden');
  }

  // Abgeschnittene Ausgabe retten: Die vollständig erzeugten Aussagen sind
  // brauchbar, nur die letzte blieb unfertig. Sie alle zu verwerfen hieße, einen
  // ganzen Abschnitt der Aufnahme zu verlieren, obwohl das Meiste vorliegt.
  //
  // Das Ergebnis gilt trotzdem als **fehlerhaft**: Der Abschnitt ist nicht
  // vollständig verarbeitet, und das muss sichtbar bleiben.
  final salvaged = _salvageCompleteClaims(output);
  if (salvaged.isNotEmpty) {
    return ParsedClaims.partial(
      salvaged,
      'Ausgabe abgeschnitten — ${salvaged.length} vollständige Aussage(n) '
      'gerettet, der Rest des Abschnitts fehlt (Token-Budget zu klein?)',
    );
  }
  return const ParsedClaims.failed(
      'Ausgabe unbrauchbar (abgeschnitten oder nicht lesbar)');
}

/// Liest alle **vollständigen** Aussage-Objekte aus einer kaputten Ausgabe.
///
/// Nutzt das feste Schema: Ein Objekt gilt nur als vollständig, wenn Text- und
/// Quellenfeld geschlossen sind. Halbe Objekte werden nicht ergänzt oder erraten.
List<RawClaim> _salvageCompleteClaims(String output) {
  final pattern = RegExp(r'\{"text":"([^"\\]*)","quellen":\[([\d,\s]*)\]\}');
  final out = <RawClaim>[];
  for (final m in pattern.allMatches(output)) {
    final text = stripReferenceArtifacts(
        m.group(1)!.replaceAll(RegExp(r'[\n\r\t]+'), ' '));
    if (text.isEmpty) continue;
    final numbers = m
        .group(2)!
        .split(',')
        .map((s) => int.tryParse(s.trim()))
        .whereType<int>()
        .toList();
    if (numbers.isEmpty) continue;
    out.add(RawClaim(text: text, sourceNumbers: numbers));
  }
  return out;
}

/// Rohes Parsen ohne Fehlerunterscheidung.
List<RawClaim> parseClaims(String output) {
  final match = RegExp(r'\{"aussagen"\s*:\s*\[.*\]\s*\}', dotAll: true)
      .firstMatch(output);
  if (match == null) return const [];

  // Rohe Steuerzeichen im JSON entschärfen. Die Grammatik verbietet sie
  // inzwischen, aber ein einzelner Ausrutscher darf nicht den gesamten
  // Abschnitt unbemerkt auf null Aussagen setzen. Zwischen den Struktur-Token
  // stehen ohnehin keine Zeilenumbrüche — sie können nur aus einem Textfeld
  // stammen und sind dort durch ein Leerzeichen ersetzbar.
  final sanitized =
      match.group(0)!.replaceAll(RegExp(r'[\n\r\t]+'), ' ');

  try {
    final decoded = jsonDecode(sanitized) as Map<String, dynamic>;
    final list = decoded['aussagen'];
    if (list is! List) return const [];
    return [
      for (final entry in list)
        if (entry is Map)
          RawClaim(
            text: stripReferenceArtifacts('${entry['text'] ?? ''}'),
            sourceNumbers: [
              for (final n in (entry['quellen'] as List? ?? const []))
                if (n is int) n else if (n is num) n.toInt(),
            ],
          ),
    ].where((c) => c.text.isNotEmpty).toList();
  } catch (_) {
    return const [];
  }
}

// ===========================================================================
// Chat (RAG): dieselbe Struktur, aber „keine Aussage" ist erlaubt
// ===========================================================================

/// Wie [claimGrammar], mit **einem** entscheidenden Unterschied: Die Liste darf
/// **leer** sein.
///
/// Bei der Zusammenfassung ist die Untergrenze von eins richtig — ein Abschnitt
/// Transkript gibt immer etwas her. Bei einer Frage ist sie falsch und
/// gefährlich: Sie zwänge das Modell, etwas zu schreiben, auch wenn die
/// Fundstellen die Frage nicht beantworten. Genau dort entstehen Halluzinationen.
///
/// Die Obergrenze ist niedriger als bei der Zusammenfassung (4 statt 8): Eine
/// Antwort auf eine konkrete Frage besteht aus wenigen Aussagen; mehr klingt
/// nach Zusammenfassung und lädt zum Auffüllen ein.
const chatGrammar = '''
root     ::= "{\\"aussagen\\":[" claims "]}"
claims   ::= (claim ("," claim){0,3})?
claim    ::= "{\\"text\\":\\"" text "\\",\\"quellen\\":[" nums "]}"
text     ::= [^"\\\\\\n\\r\\t]+
nums     ::= num ("," num){0,9}
num      ::= [1-9] [0-9]*
''';

/// Baut den Prompt für eine Frage an die Fundstellen.
///
/// Die Sätze sind **fundstellen-lokal** ab 1 nummeriert, wie beim Chunking in
/// M6b — die Rückabbildung auf die echten Sätze macht der Code, nicht das
/// Modell.
String buildChatPrompt({
  required String question,
  required List<TranscriptSentence> passages,
}) {
  final body = StringBuffer();
  for (var i = 0; i < passages.length; i++) {
    body.writeln('[${i + 1}] ${passages[i].text}');
  }
  return '''
Beantworte die FRAGE ausschliesslich aus den nummerierten SAETZEN unten.

Jede Aussage MUSS im Feld "quellen" die Nummern der Saetze angeben, aus denen
sie stammt. Verwende ausschliesslich Informationen aus diesen Saetzen.

Beantworten die Saetze die Frage, gib mindestens eine Aussage an.
Beantworten sie die Frage NICHT, gib keine Aussage an — eine leere
Aussagenliste ist erlaubt und dann die richtige Antwort.

WICHTIG: Das Feld "text" enthaelt NUR die Aussage selbst. Schreibe dort KEINE
Satznummern und keine Hinweise wie "(Saetze 4, 6)".

FRAGE: $question

SAETZE:
$body''';
}

/// Liest die Modellausgabe **einer Chat-Antwort**.
///
/// Unterschied zu [parseClaimsResult] an genau einer Stelle: Die **leere**
/// Aussagenliste `{"aussagen":[]}` ist hier ein **gültiges Ergebnis**, kein
/// Fehler. Sie ist die Art, auf die das Modell „ich finde dazu nichts" sagen
/// kann — von `chatGrammar` ausdrücklich erlaubt und im Prompt ausdrücklich
/// verlangt.
///
/// Ohne diese Unterscheidung würde die ehrlichste aller Antworten als
/// unbrauchbare Ausgabe gemeldet — und der Chat hätte genau den Anreiz, den er
/// nicht haben darf: lieber etwas schreiben als nichts.
ParsedClaims parseChatClaims(String output) {
  // Reihenfolge mit Absicht: **erst** nach echten Aussagen sehen, dann nach der
  // leeren Liste. Andersherum gewinnt jedes `{"aussagen":[]}`, das zufaellig im
  // Text steht — und llama-cli gibt den Prompt mit aus. Ein Beispiel-JSON in
  // der Anweisung wuerde so die echte Antwort verschlucken; genau das ist beim
  // ersten Real-Lauf passiert. Deshalb steht im Prompt auch kein JSON mehr.
  final claims = parseClaims(output);
  if (claims.isNotEmpty) return ParsedClaims.ok(claims);
  if (RegExp(r'\{"aussagen"\s*:\s*\[\s*\]\s*\}').hasMatch(output)) {
    return const ParsedClaims.ok([]);
  }
  return parseClaimsResult(output);
}
