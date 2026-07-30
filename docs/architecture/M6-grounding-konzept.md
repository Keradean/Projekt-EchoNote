# M6 — Grounding-Erzwingung (Konzept, vor der Umsetzung)

> **Zur Freigabe.** Die DoD von M6 ist nicht „erzeugt eine Zusammenfassung", sondern:
> **jede Aussage ist auf konkrete Sätze/Zeitstempel rückführbar, und was sich nicht
> belegen lässt, erscheint nicht.** Dieses Dokument klärt den Mechanismus, bevor
> Pipeline oder UI gebaut werden.

## Ausgangslage: Was ein Prompt leisten kann — und was nicht

Ein Prompt ist eine **Bitte**, keine Garantie. Spike A hat das gezeigt: Derselbe
Prompt, der das 7B zu treuem Verhalten brachte, hinderte das 3B nicht daran, einen
Abgabetermin zu erfinden. Der Prompt ist damit die erste, aber die **schwächste**
Schicht. Die Garantie muss danach kommen — programmatisch.

### Gemessene Voraussetzungen (an unserer Runtime geprüft)

| Hebel | Status | Konsequenz |
|-------|--------|-----------|
| `--grammar-file` (GBNF) | ✅ funktioniert (7B, valides JSON mit Quellen) | **Struktur ist erzwingbar** |
| `-j` / `-jf` (JSON-Schema) | ❌ **defekt in dieser Revision** — „Failed to initialize samplers" bei *jedem* Schema, auch trivialem | Grammatik wird direkt als GBNF geschrieben, nicht aus JSON-Schema erzeugt |

Das ist mehr als ein Umweg: Ohne funktionierende Constraint wäre „jede Aussage trägt
eine Quelle" reine Prompt-Hoffnung. Mit GBNF ist eine Ausgabe **ohne** Quellenangabe
syntaktisch unmöglich.

---

## 1. Der Erzwingungs-Mechanismus: drei Schichten

### Schicht 1 — Struktur (GBNF, beim Sampling)
Das Modell darf ausschließlich diese Form erzeugen:

```
root   ::= "{\"aussagen\":[" claims "]}"
claim  ::= "{\"text\":\"" text "\",\"quellen\":[" nums "]}"
nums   ::= num ("," num)*        # mindestens EINE Quelle
```

Damit ist ausgeschlossen: freier Fließtext, Aussagen ohne Quellenfeld, kaputtes JSON.
**Nicht** ausgeschlossen: eine Quelle, die zwar existiert, die Aussage aber nicht deckt.
Genau dafür sind die nächsten Schichten da.

### Schicht 2 — Referenz-Gültigkeit (deterministisch)
Die Sätze gehen nummeriert in den Prompt (`[1] … [n]`). Nach der Generierung:
- jede Nummer muss **im gültigen Bereich** liegen → sonst Aussage verworfen;
- Nummern werden auf **echte `SentenceId` + `audio_ref` + Zeitstempel** abgebildet.

Ergebnis: Jede überlebende Aussage hat einen anklickbaren Beleg (M4-Sprungpfad).

### Schicht 3 — Inhaltsdeckung (das eigentliche Tor)
Hier wird geprüft, ob die zitierten Sätze die Aussage **tragen** — nicht nur, ob sie
existieren. Zwei Prüfungen, bewusst unterschiedlich hart:

**3a — Harte Sperre: Fakten-Token.** Jede **Zahl, jedes Datum und jedes
Eigennamen-artige Token** in der Aussage muss in den zitierten Sätzen vorkommen.
Verstoß = Aussage wird **verworfen**, ohne Ermessen.

*Warum genau diese Token:* Der reale Schadensfall aus Spike A war ein **erfundenes
Datum**. Erfundene Fakten sind fast immer Zahlen, Daten oder Namen — und die lassen
sich deterministisch und sprachunabhängig prüfen. Diese Sperre hätte den 3B-Fehler
gefangen.

**3b — Weiche Prüfung: lexikalische Deckung.** Der Anteil der Inhaltswörter der
Aussage, die in den zitierten Sätzen vorkommen, muss über einer Schwelle liegen
(Stammform-tolerant über Präfixvergleich, da Deutsch flektiert). Darunter: verworfen.

*Grenze, ausdrücklich benannt:* Das ist **keine semantische Verifikation**. Eine
Aussage, die mit denselben Wörtern das Gegenteil behauptet („nicht" eingefügt), würde
3b passieren. Echte Entailment-Prüfung bräuchte ein NLI-Modell — zusätzliche ~500 MB
und selbst fehlbar. **Bewusst v2**, hier dokumentiert statt stillschweigend erhofft.

### Schicht 0 — Prompt
Bleibt (strenge Regeln, `temp 0`), aber **als Qualitätshilfe, nicht als Garantie**.

---

## 2. Entscheidung: Was passiert mit einer unbelegten Aussage?

**Verworfen — nicht markiert.** Begründung:

Eine als „unsicher" markierte Aussage steht trotzdem in der Zusammenfassung und wird
gelesen. Der Zweck der Zusammenfassung ist Lernen; eine falsche Aussage mit Warnhinweis
wird trotzdem mitgenommen. Der Wert des Artefakts ist „**alles hier ist belegt**" —
diese Zusage verträgt keine Ausnahme.

Aber Verwerfen darf nicht **stillschweigend** geschehen — sonst wäre nicht erkennbar,
dass etwas fehlt. Deshalb:

| Situation | Verhalten |
|-----------|-----------|
| Aussage nicht belegbar | Aus der Zusammenfassung **entfernt**; zählt in einen sichtbaren Zähler |
| Zusammenfassung fertig | Hinweis: „N Aussagen wurden verworfen, weil sie sich nicht belegen ließen" — verworfene Aussagen bleiben zur Einsicht abrufbar |
| **Ablehnungsquote > 30 %** | **Ganze Zusammenfassung abgelehnt.** Wenn ein Drittel unbelegt war, ist das Ergebnis als Ganzes nicht vertrauenswürdig; ein stark gefiltertes Restartefakt sähe vollständig aus, wäre es aber nicht. Der Nutzer erfährt das, statt ein löchriges Ergebnis zu bekommen |
| Aussage zitiert einen **unsicheren** Satz (`isUncertain`) | **Behalten, aber Unsicherheit vererbt** und markiert — der Beleg existiert ja, er ist nur unzuverlässig. Das ist genau der `[Unklare Passage]`-Fall aus M4 |
| **Abschnitt gar nicht verarbeitbar** (Modellausgabe abgeschnitten/unlesbar) | **Als Fehlstelle ausgewiesen**, mit den betroffenen Satznummern. Nachgetragen in (b)/(d): Das ist das **Spiegelbild** der Halluzination — nicht Erfundenes, das drinsteht, sondern Belegtes, das fehlt. Ohne diesen Ausweis sähe die Zusammenfassung vollständig aus. Vollständig erzeugte Aussagen eines abgeschnittenen Abschnitts werden gerettet; die Fehlstellen-Markierung entfällt dadurch **nicht** |

---

## 3. Echte Grounding-Verifikation (über den `answer_key` hinaus)

Der Spike-A-Regressionstest bleibt als **Mindestprüfung** im CI. Er ist kuratiert und
kennt seine eigenen Fallen — er beweist, dass die Sperre *funktioniert*, nicht, dass sie
*auf echtem Material greift*. Dafür drei zusätzliche Verfahren:

### V1 — Unabhängiger Faktencheck gegen das Gesamttranskript (automatisch, nicht zirkulär)
Für die **fertige** Zusammenfassung: Jede Zahl, jedes Datum, jeder Eigenname muss
**irgendwo im vollständigen Transkript** vorkommen — unabhängig davon, welche Sätze das
Modell zitiert hat.

Das ist bewusst ein **anderer** Prüfpfad als Schicht 3a (die nur gegen die *zitierten*
Sätze prüft). Ein Fakt, der nirgends im Transkript steht, ist frei erfunden — das
erkennt dieser Sweep auch dann, wenn die Zitat-Zuordnung selbst schon fehlerhaft war.
Läuft vollautomatisch an echtem Vorlesungsaudio.

### V2 — Adversariale Injektion (beweist, dass die Sperre Zähne hat)
In die LLM-Ausgabe wird an echtem Material eine erfundene Aussage eingeschleust
(„Die Klausur findet am 3. April statt", Datum kommt im Transkript nicht vor). Das Tor
**muss** sie verwerfen. Ohne diesen Test wäre nicht belegt, dass die Prüfung auf realen
Daten greift und nicht nur auf den Fixtures — dieselbe Mutationsproben-Haltung wie in
M5/M5.5.

### V3 — Kennzahlen + Stichprobe am echten Vorlesungsaudio
Vollständiger Lauf (Audio → Transkript → Zusammenfassung) mit Bericht:
Aussagen gesamt · verworfen (nach Sperre) · Unsicherheit geerbt · Ablehnungsquote.
Anschließend Stichprobe: einzelne Aussagen über den M4-Sprung am Original gegenhören.
Auffällige Werte (z. B. hohe Verwerfungsquote) sind selbst ein Befund.

---

## 4. Einbettung in die bestehenden Invarianten

- **Sequenzielles Laden:** Die Zusammenfassung läuft unter `withModel(ModelKind.llm)`;
  Whisper ist vorher entladen. Gemessene Grenze: 7,5 GB LLM + ~3 GB OS/App = 10,6 GB
  von 16 GB (koresident mit Whisper wären es 12,4 GB).
- **Kontextgrenze und Kartierung:** Ein 90-min-Transkript passt nicht in 4096 Token.
  Die Zusammenfassung entsteht **chunkweise** (map), danach werden die Aussagen
  zusammengeführt (reduce). **Wichtig:** Der Reduce-Schritt ist selbst eine
  Halluzinationsfläche — er darf **nur bereits geprüfte Aussagen auswählen und
  zusammenfassen**, und das Ergebnis durchläuft **dasselbe Tor erneut**.
- **Referenz-Integrität (M5.5):** Die Belegkette Aussage→Satz→Zeitstempel ruht auf den
  Fremdschlüsseln, die dort nachgerüstet wurden.

## 5. Was dieses Konzept ausdrücklich NICHT leistet

1. **Keine semantische Entailment-Prüfung** — Wortdeckung ≠ Bedeutungsdeckung
   (Negation, Umkehrung). v2 mit NLI-Modell.
2. **Keine Prüfung der inhaltlichen Vollständigkeit** — ob das Modell etwas Wichtiges
   *überging*, prüft niemand. Das Versprechen ist „nichts Erfundenes", nicht „nichts
   Ausgelassenes". **Abgegrenzt davon** (und seit (b)/(d) sehr wohl geprüft): der
   **technische** Verlust ganzer Abschnitte. Ein Abschnitt, dessen Ausgabe unbrauchbar
   war, wird erkannt, in `SummaryRun.isIncomplete` geführt und dem Nutzer als Fehlstelle
   angezeigt. Die Grammatik erzwingt mindestens eine Aussage je Lauf — „null Aussagen"
   kann daher keine ehrliche Antwort sein, sondern nur ein verlorenes Ergebnis.
3. **Keine Absicherung gegen falsche Transkription** — steht ein Fehler schon im
   Transkript, ist er belegt und wird übernommen. Dagegen wirken M3-Guardrails und die
   Confidence-Markierung, nicht dieses Tor.

---

> **Nächster Schritt nach Freigabe:** Umsetzung in kleinen Schritten —
> (a) Verifikationstor + Tests inkl. adversarialer Injektion,
> (b) GBNF-gestützte Generierung + Chunking,
> (c) Real-Lauf an echtem Vorlesungsaudio mit Kennzahlen, (d) UI.
