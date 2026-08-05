# RAG-Chat — Konzept und Sondierung (01.08.2026)

> **Status: Konzept, kein Bau.** Wie bei M6 wird erst der Erzwingungs-Mechanismus
> vorgelegt und freigegeben, dann gebaut. Alle Zahlen aus vorhandenen Messungen dieses
> Projekts; was ungemessen ist, steht als solches da.

## Die eine Regel, aus der alles Übrige folgt

Der Chat ist das interaktive Geschwister der Zusammenfassung (M6) und steht unter
demselben Prinzip: **Jede Aussage ist aus den Transkripten belegt oder wird nicht
gegeben.** Ein Chat ist dabei gefährlicher als eine Zusammenfassung, aus zwei Gründen:

1. **Die Frage kommt von außen.** Eine Zusammenfassung arbeitet über Material, das
   garantiert vorhanden ist. Eine Frage kann sich auf etwas beziehen, das in den
   Aufnahmen **gar nicht vorkommt** — und genau dort erfindet ein Sprachmodell am
   liebsten.
2. **Der Ton verführt.** Ein Chatfenster suggeriert einen Gesprächspartner, der die
   Antwort weiß. Eine Zusammenfassung liest man misstrauischer als eine Antwort, die
   scheinbar direkt auf die eigene Frage kommt.

Daraus folgt die schärfste Einzelentscheidung dieses Konzepts, gleich vorweg:
**Der Chat darf keinen Satz ohne Belegkette ausgeben — und „ich weiß es nicht" ist eine
vollwertige, häufige, erwünschte Antwort.**

---

## 1. Retrieval — wie werden die passenden Sätze gefunden?

### 1.1 Problem

Zu einer Frage müssen aus bis zu mehreren tausend Transkriptsätzen diejenigen gefunden
werden, die sie beantworten könnten. Was hineingereicht wird, bestimmt zugleich, was das
Modell überhaupt belegen **kann**.

### 1.2 Anforderungen

1. **Offline**, lokal, ohne zusätzliche Modelle, wenn es ohne geht (Kap. 11: „**Kein**
   Embedding-/VAD-Modell-Zoo in v1 über das Nötige hinaus").
2. Deutsche Sprache: Komposita, Umlaute, Flexion.
3. Das Ergebnis muss **Satz-IDs** liefern, nicht nur Text — sonst gibt es keine Belege.
4. Es muss in den Kontext passen (siehe 1.5).

### 1.3 Optionen

| | **(a) FTS5 (vorhanden)** | **(b) Embeddings + sqlite-vec** | **(c) beides, Hybrid** |
|---|---|---|---|
| Vorhanden? | **ja, seit M5** — zwei Indizes: `unicode61 remove_diacritics 2` (Wort) + `trigram` (Substring/Komposita) | nein: kein Embedding-Modell im Cache, `llama-embedding` nicht gebaut, sqlite-vec nicht eingebunden | Teil (a) vorhanden |
| Zusätzliche Artefakte | keine | Embedding-Modell (~300 MB–1 GB), sqlite-vec-Extension (native, muss in die gebündelte SQLite laden) | wie (b) |
| Findet „anders formuliert" | **nein** — wer „Fristverlängerung" fragt, findet „Abgabe verschoben" nicht | ja, das ist ihr Zweck | ja |
| Findet Komposita/Teilwörter | **ja**, dafür ist der Trigram-Index da (M5 gemessen) | mittelmäßig | ja |
| Rechenaufwand je Frage | vernachlässigbar | Frage einbetten (~50–200 ms) + Vektorsuche | beides |
| Aufwand bis lauffähig | **null** | mittel–groß (Modell, Extension, Indexpflege, Migration, Neu-Einbettung bei jeder Transkriptänderung) | groß |
| Risiko für den FLOOR | keins | zusätzliche RAM-Last neben Whisper/LLM; Extension muss auf jeder Plattform laden | dito |

### 1.4 Vor- und Nachteile

**FTS5 allein** ist heute komplett vorhanden, deutsch getestet und liefert genau das, was
die Belegkette braucht: `SearchHit` trägt `sentenceId`, `recordingId` und `audioRef`
(`echonote_database.dart:900-928`). Der Preis ist echt und darf nicht kleingeredet
werden: Wer nach Bedeutung fragt und nicht nach Wortlaut, findet nichts. Für „Was hat er
über das Zeitquantum gesagt?" reicht es; für „Worum ging es in der zweiten Hälfte?" nicht.

**Embeddings** lösen genau diese Lücke — und ziehen eine Kette nach sich, die dieses
Projekt bisher bewusst vermieden hat: ein weiteres Modell, eine native SQLite-Extension,
eine zweite Indexpflege (was passiert beim Löschen einer Aufnahme? beim erneuten
Transkribieren?), und eine Migration. Jede dieser Stellen ist eine, an der ein Beleg ins
Leere zeigen kann.

**Hybrid** ist der fachlich beste Weg und der teuerste. Er ist auch nicht der erste
Schritt: Ohne FTS-Variante im echten Gebrauch weiß niemand, **wie oft** die semantische
Lücke tatsächlich weh tut.

### 1.5 Die Kontextgrenze bestimmt die Größenordnung — gerechnet

- `LlamaOptions.contextSize = 4096` (`llama_runner.dart:29`).
- M6 rechnet mit **6000 Zeichen ≈ 1500 Token** je Chunk und lässt den Rest für
  Anweisung und Ausgabe (`chunking.dart:40`).
- Real gemessen: 9-min-Aufnahme = **102 Sätze**, 10-min-Testaudio = **167 Sätze** ⇒ grob
  **10–17 Sätze je Minute**. Eine 90-min-Vorlesung ≈ **1 000–1 500 Sätze**, ein Projekt
  mit fünf Vorlesungen ≈ **5 000–7 500**.

Daraus folgt: In den Prompt passen **etwa 30–60 Sätze**. Das Retrieval muss also aus
Tausenden auf einige Dutzend eindampfen — und genau diese Auswahl entscheidet, was
belegbar ist. **Was nicht gefunden wird, existiert für die Antwort nicht.** Das ist keine
Schwäche des Grounding-Tors, sondern eine Eigenschaft von RAG, und der Chat muss sie
zugeben können (siehe Abschnitt 3).

### 1.6 Empfehlung

**(a) FTS5 für den ersten Chat**, mit drei Zutaten, die den Wortlaut-Nachteil abfedern,
ohne ein Modell hinzuzufügen:

1. **Beide vorhandenen Indizes nutzen** (Wort + Trigram) — steht schon so in
   `search()`.
2. **Mehrere Suchbegriffe je Frage** statt der Frage als Ganzes: Inhaltswörter der Frage
   einzeln und paarweise suchen, Treffer vereinigen. Kein Modell nötig, deutliche
   Trefferverbesserung gegenüber einer Phrasensuche.
3. **Nachbarsätze mitgeben** (±2 um jeden Treffer): Gesprochene Sprache verteilt einen
   Gedanken über mehrere Sätze — dieselbe Beobachtung, die in M6 zum `coverageWindow`
   führte. **Wichtig:** Diese Nachbarn kommen in den *Prompt*, sie dürfen aber die
   Deckungsprüfung nicht aufweichen (siehe 2.5).

**Embeddings bleiben ein eigener, späterer Schritt** — mit einem Auslöser statt einem
Bauchgefühl: Wenn die Diagnose zeigt, dass Fragen regelmäßig an „nichts gefunden"
scheitern, obwohl der Stoff in den Aufnahmen steht. Dafür sollte der Chat von Anfang an
**mitzählen**, wie oft er nichts findet.

### 1.7 Begründung

Der Umweg über Embeddings kostet ein Modell, eine native Extension und eine zweite
Indexpflege — und liefert **keinen einzigen zusätzlichen Beleg**, sondern nur andere
Kandidaten. Das Grounding-Tor, also der Teil, der das Kernprinzip trägt, arbeitet in
beiden Fällen identisch. Es ist deshalb richtig, zuerst den Mechanismus zu bauen, der
das Versprechen hält, und die Trefferqualität danach zu verbessern — gemessen statt
vermutet.

---

## 2. Grounding — wie wird erzwungen, dass die Antwort belegt ist?

### 2.1 Die gute Nachricht: das M6-Tor ist wiederverwendbar

`GroundingGate.verify` (`packages/domain/lib/src/grounding.dart:169`) hat die Signatur

```dart
GroundingResult verify({
  required List<RawClaim> claims,
  required List<TranscriptSentence> sentences,
})
```

Darin steckt **nichts Zusammenfassungs-Spezifisches**. Es prüft Aussagen gegen eine
Satzmenge:

- **Schicht 2** — jede Quellennummer muss existieren, keine Aussage ohne Quelle
  (`:177-193`).
- **Schicht 3a** — harte Sperre: Zahlen und Monatsnamen der Aussage müssen in den
  **zitierten** Sätzen vorkommen, ohne Fenster (`:201-210`).
- **Schicht 3b** — Wortdeckung ≥ 60 % gegen die zitierten Sätze plus Umfeld
  (`:212-219`).
- **Gesamturteil** — ab 30 % Verwerfungsquote oder wenn nichts übrig bleibt, gilt das
  Ganze als abgelehnt (`:229-236`).

Dazu kommt die **strukturelle** Hälfte, die vor dem Tor greift: die GBNF-Grammatik
`claimGrammar` (`claim_protocol.dart:24-27`) erzwingt

```
{"aussagen":[{"text":"…","quellen":[n,…]}]}
```

Eine Ausgabe ohne Quellenangabe ist damit **syntaktisch unmöglich**, nicht bloß
unerwünscht. Genau das ist der Unterschied zwischen Bitte und Garantie — und der Grund,
warum „Prompt allein reicht nicht" hier bereits gelöst ist.

**Antwort auf die Frage: Ja, das Tor kann unverändert wiederverwendet werden.** Der Chat
braucht kein zweites Verifikationssystem, sondern nur eine andere Satzmenge und eine
andere Auswertung des Ergebnisses.

### 2.2 Was der Chat zusätzlich braucht

| | M6 (Zusammenfassung) | Chat |
|---|---|---|
| Satzmenge | ganzes Transkript, chunkweise | **nur die gefundenen Passagen** |
| Nummerierung | chunk-lokal → global (`chunking.dart:27`) | passagen-lokal → global, **dasselbe Muster** |
| Ergebnis bei Teilverwerfung | Rest behalten, Quote anzeigen | **strenger**, siehe 2.4 |
| `coverageWindow` | 1 (Nachbarsätze zählen mit) | **0**, siehe 2.5 |
| Leeres Ergebnis | „Zusammenfassung abgelehnt" | „steht nicht in den Aufnahmen" (Abschnitt 3) |

### 2.3 Der Ablauf einer Frage

```
Frage
 └─> Retrieval (FTS5, beide Indizes)         -> Treffer + Nachbarn, 30-60 Sätze
      └─> Prompt: Sätze durchnummeriert 1..k, Frage, Anweisung
           └─> llama.cpp mit claimGrammar, --temp 0   -> {"aussagen":[…]}
                └─> Nummern passagen-lokal -> global (wie chunking.dart:27)
                     └─> GroundingGate.verify(claims, gefundeneSätze)
                          ├─ akzeptiert  -> Antwort mit Belegen (Zeitstempel, Sprung)
                          └─ verworfen   -> fällt weg, wird gezählt und ist einsehbar
```

Nichts davon ist neu außer dem ersten und dem letzten Schritt.

### 2.4 Strenger als M6: die Schwelle für „unbrauchbar"

Bei einer Zusammenfassung ist eine Verwerfungsquote von 25 % vertretbar — das Ergebnis
bleibt ein nützlicher Überblick, und die verworfenen Aussagen sind einsehbar (M6c hat
real MAP 25,8 % / REDUCE 12,5 % gemessen). Bei einer **Antwort auf eine konkrete Frage**
ist das anders: Wer fragt „Wann ist die Klausur?", bekommt eine Aussage. Fällt die durch,
gibt es keinen „Rest", der noch nützlich wäre.

**Vorschlag:** Der Chat zeigt ausschließlich akzeptierte Aussagen. Bleibt keine übrig,
lautet die Antwort „das steht nicht in den Aufnahmen" — und die verworfenen Aussagen
bleiben aufklappbar sichtbar, damit man sieht, dass das Modell etwas *behauptet* hat und
woran es scheiterte. Das ist dieselbe Haltung wie in M6 („verwerfen statt markieren"),
nur ohne Restverwertung.

### 2.5 Ein Fallstrick, der ohne genaues Hinsehen durchrutscht

`coverageWindow` zählt in M6 die **Nachbarsätze** zur Wortdeckung mit — sinnvoll, weil
ein Gedanke sich über aufeinanderfolgende Sätze verteilt (`grounding.dart:153-163`).

Beim Chat ist die Satzliste aber eine **Aneinanderreihung disjunkter Fundstellen**: Satz
17 aus Minute 3 kann direkt neben Satz 402 aus Minute 40 stehen. Ein Fenster von ±1 würde
dann Wörter aus einem **thematisch fremden** Satz als Deckung anrechnen — und damit genau
die Hintertür öffnen, gegen die das Tor gebaut wurde.

**Deshalb: `coverageWindow: 0` für den Chat.** Die Nachbarsätze dürfen im Prompt stehen
(sie helfen dem Modell beim Verstehen), aber sie zählen bei der Prüfung nur, wenn das
Modell sie auch **zitiert** hat. Alternativ müsste das Fenster Fundstellen-Grenzen
respektieren — mehr Mechanik für denselben Zweck.

---

## 3. Wenn die Aufnahmen die Frage nicht beantworten

Das ist kein Sonderfall, sondern der **häufigste** Fall bei einem ehrlichen Chat. Drei
Stellen, an denen es auftreten kann, mit je eigener Antwort:

| Stelle | Erkennung | Antwort an den Nutzer |
|---|---|---|
| **Retrieval findet nichts** | Trefferliste leer | „Zu dieser Frage steht nichts in den Aufnahmen." — **das LLM wird gar nicht erst gestartet** |
| **Modell liefert keine Aussage** | `{"aussagen":[]}` — von der Grammatik ausdrücklich erlaubt | dieselbe Antwort |
| **Alle Aussagen fallen durch das Tor** | `GroundingResult.accepted` leer | „Ich finde dazu nichts Belegtes in den Aufnahmen." plus einsehbare verworfene Aussagen |

Zwei Dinge daran sind wichtig:

**Die Grammatik muss die leere Liste zulassen.** `claims ::= claim ("," claim){0,7}`
(`claim_protocol.dart:26`) verlangt derzeit **mindestens eine** Aussage — für eine
Zusammenfassung richtig, für den Chat falsch: Sie zwänge das Modell, etwas zu erfinden,
wenn nichts da ist. Der Chat braucht eine Variante, in der `aussagen` leer sein darf.
**Das ist die einzige nötige Änderung an der Grammatik.**

**Der billigste Fall zuerst.** Findet das Retrieval nichts, ist die Antwort ohne
Modelllauf klar. Das spart auf dem FLOOR Minuten und ist zugleich die ehrlichste
Reaktion: Es gibt nichts zu belegen.

---

## 4. Modell-Lifecycle — passt der Chat in Invariante 1?

**Ja, ohne Änderung am Mechanismus, aber mit einer neuen Unbequemlichkeit.**

Der Chat läuft wie die Zusammenfassung unter `manager.withModel(ModelKind.llm, …)` — das
ist derselbe Weg wie `runSummaryProvider` (`di.dart`). Damit ist ausgeschlossen, dass
Whisper und das 7B-Modell gleichzeitig im Speicher liegen (gemessen: 1 804 MB + 7 547 MB
gegen 16 GB FLOOR, Kap. 09).

Die Unbequemlichkeit ist der **Nutzungsrhythmus**: Eine Zusammenfassung startet man
einmal und wartet. Ein Chat ist eine Folge kurzer Fragen — und jede würde das Modell neu
laden, wenn zwischendurch etwas anderes die Sperre nimmt. Auf dem FLOOR sind das je Frage
mehrere Sekunden Ladezeit **vor** der eigentlichen Antwort.

Zwei Konsequenzen für den Zuschnitt:

- **Der Chat ist ein Modus, kein Nebenher.** Solange er offen ist, hält er das Modell —
  eine automatisch angestoßene Transkription (M10) müsste warten, statt das Modell
  wegzuziehen. Die Modell-Sperre leistet das bereits; die Oberfläche muss es nur
  **sagen** (wie beim Löschen während eines Laufs, 5.2).
- **Whisper-Läufe und Chat schließen sich aus.** Das ist keine neue Einschränkung,
  sondern Invariante 1, jetzt an einer Stelle spürbar, wo sie vorher nicht wehtat.

Auf einer GPU-Maschine (M12) entspannt sich das: Whisper belegt dort VRAM statt RAM.
Ob LLM **und** Whisper dann koresident sein dürfen, ist **ungemessen** und ändert nichts
an der Empfehlung — die Sperre bleibt, bis jemand es misst.

---

## 5. Umfang für v1 des Chats

### 5.1 Optionen

| | **(a) Einzelfrage** | **(b) Verlauf im Kontext** | **(c) Verlauf + Rückfragen** |
|---|---|---|---|
| Prompt | Frage + Passagen | Frage + vorige Frage/Antwort + Passagen | dito, plus Klärungsfragen |
| Kontextbudget | ~30–60 Sätze | **deutlich weniger** für Passagen | am wenigsten |
| Belegprüfung | unverändert | „laut vorheriger Antwort" ist **keine** Quelle | mehrdeutig |
| Risiko | gering | Aussagen können sich auf frühere Antworten statt aufs Transkript stützen | hoch |

### 5.2 Empfehlung: (a) Einzelfrage mit Beleg

Konkret für v1:

- Eine Frage, eine Antwort, je Aussage Belege mit **Zeitstempel** und **Sprung zur
  Originalstelle** — derselbe `AudioLocator`-Pfad wie in M4/M6d, **keine zweite
  Sprunglogik** (Invariante 4).
- Der Verlauf wird **angezeigt** (man sieht die vorigen Fragen), aber **nicht in den
  Prompt gegeben**.
- Geltungsbereich pro Frage sichtbar wählbar: diese Aufnahme oder dieses Projekt. Die
  Suche ist global (5.3), also muss die Einschränkung ausdrücklich sein.
- Verworfene Aussagen aufklappbar, mit Grund — wie im M6-UI.

### 5.3 Begründung

Der Verlauf im Kontext ist der Punkt, an dem RAG-Chats üblicherweise ihre Belegtreue
verlieren: Eine Aussage stützt sich auf die vorherige Antwort, die sich auf die davor
stützt — und irgendwo in der Kette war eine Aussage nur *fast* belegt. Das
Grounding-Tor kann das nicht auffangen, weil es Aussagen gegen **Transkriptsätze** prüft,
nicht gegen frühere Modellausgaben.

Dazu kommt die nüchterne Rechnung aus 1.5: Jeder Satz Verlauf im Prompt ist ein Satz
Transkript weniger. Bei 4096 Token ist das kein theoretisches Problem.

Mehrfachfragen mit Verlauf bleiben ein späterer Schritt — und dann mit einer
ausdrücklichen Antwort auf die Frage, wie eine Aussage belegt sein soll, die sich auf
eine frühere Antwort bezieht.

---

## Was zu bauen wäre (Schätzung, nichts davon gebaut)

| Schritt | Umfang | Anmerkung |
|---|---|---|
| Retrieval aus der Frage (Begriffe, beide Indizes, Nachbarn) | klein–mittel | nutzt vorhandenes `search()` |
| Chat-Grammatik (leere Aussagenliste erlaubt) | **klein** | einzige Grammatikänderung |
| Prompt-Bau + passagen-lokale Nummerierung | klein | Muster aus `chunking.dart` |
| `GroundingGate` mit `coverageWindow: 0` anwenden | **null** | vorhandener Vertrag |
| „Nichts gefunden"-Wege (drei Stellen) | klein | |
| Chat-UI mit Belegen und Sprung | mittel | `AudioLocator` vorhanden |
| Zähler „wie oft nichts gefunden" | klein | Auslöser für die Embedding-Entscheidung |

**Der teuerste Teil ist nicht das Grounding — das steht.** Es ist das Retrieval und die
Oberfläche.

## Offene Fragen, die vor dem Bau zu entscheiden sind

1. **Geltungsbereich:** eine Aufnahme, ein Projekt oder alles? Die FTS-Indizes kennen
   kein Projekt (die Suche ist global, siehe M11c) — eine Einschränkung müsste über
   `recording_id` nachgelagert filtern.
2. **Wie viele Aussagen je Antwort?** M6 erlaubt bis zu 8 (`{0,7}`). Für eine Antwort
   sind 1–3 realistischer; mehr klingt nach Zusammenfassung.
3. **Modellgröße:** 7B wie bei M6, oder reicht für Frage-Antwort das 3B (liegt im Cache)?
   Spike A hat 3B **für Zusammenfassungen** als halluzinationsanfällig verworfen — ob das
   für belegte Einzelantworten unter Grammatikzwang auch gilt, ist **ungemessen** und
   wäre ein billiger Vorab-Test mit dem vorhandenen `real_grounding_harness.dart`.
