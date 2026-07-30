# EchoNote

EchoNote nimmt Vorlesungen auf, transkribiert sie, macht sie durchsuchbar und erzeugt
daraus eine Zusammenfassung, in der **jede Aussage auf konkrete Transkriptsätze
zurückführbar** ist. Die Verarbeitung läuft vollständig lokal auf dem eigenen Rechner —
ohne Cloud, ohne Netzverbindung im Betrieb, ohne Telemetrie. Das Projekt ist auf
Linux-Desktop zugeschnitten und befindet sich in der Eigenerprobung; v1 ist
funktional vollständig, aber nicht als Installationspaket verfügbar.

---

## 1. Grundprinzipien

Drei Prinzipien sind nicht verhandelbar. Sie stehen hier nicht als Absichtserklärung,
sondern mit der technischen Konsequenz, die sie im Code haben.

### Keine Halluzinationen

Die Zusage lautet nicht „das Modell ist angewiesen, nichts zu erfinden" — ein Prompt ist
eine Bitte, keine Garantie. Sie wird an vier Stellen erzwungen:

- **VAD-Gating vor der Transkription.** Whisper-Modelle erzeugen bei Stille Phantomtext.
  Silero-VAD sitzt deshalb unmittelbar vor dem Whisper-Aufruf und entfernt Stille aus
  dem Modell-Input — **nicht** aus der Aufnahme (siehe Invariante 2).
- **Confidence je Satz.** Sätze unterhalb der Schwelle werden als
  `[Unklare Passage HH:MM:SS]` markiert, in der Oberfläche mit Warnfarbe und kräftiger
  Kante, nicht dezent ausgegraut. Unsicheres wird gekennzeichnet, nie ergänzt.
- **Grammatik-erzwungene Belegpflicht.** Die Zusammenfassung wird über eine
  GBNF-Grammatik erzeugt, die eine Aussage **ohne** Quellenangabe syntaktisch unmöglich
  macht.
- **Verwerfen statt Markieren.** Ein nachgelagertes Tor (`GroundingGate`) prüft jede
  Aussage gegen ihre zitierten Sätze — Referenz-Gültigkeit, harte Sperre auf
  Zahlen/Datumsangaben, Wortdeckung ≥ 0,6. Unbelegtes wird **entfernt**, gezählt und
  bleibt einsehbar. Ab 30 % Verwerfungsquote gilt die ganze Zusammenfassung als
  abgelehnt und wird gar nicht erst angezeigt: Ein stark gefiltertes Restartefakt sähe
  vollständig aus, wäre es aber nicht.

Die Grenze dieser Prüfung ist im Produkt benannt, nicht nur in der Dokumentation:
*„Belegt heißt: Der Wortlaut ist durch die zitierten Sätze gedeckt — der Sinn wurde
nicht geprüft."* Eine Aussage, die mit denselben Wörtern das Gegenteil behauptet, käme
durch. Semantische Prüfung (NLI) ist nicht Teil von v1.

### Privacy-First

- Kein automatischer Upload, keine Telemetrie, keine Cloud-Dienste. Der einzige
  vorgesehene Netzvorgang ist ein einmaliger, bestätigter Modell-Download.
- Der Speicherort ist wählbar (`ECHONOTE_STORAGE_DIR`); Daten liegen als Dateien plus
  eine SQLite-Datenbank darunter.
- **Löschen löscht wirklich.** Fremdschlüssel mit `ON DELETE CASCADE` räumen die
  Besitzkette Projekt → Aufnahme → Segment → Satz/Zusammenfassung ab; Datenbank-Trigger
  verlängern den Cascade bis in die FTS5-Virtualtabellen, die ein Fremdschlüssel nicht
  erreicht. Ohne diese Trigger blieben gelöschte Inhalte durchsuchbar.
- Die Lösch-Bestätigung nennt Zahlen und verspricht nur, was sie einlöst: „im Programm
  gelöscht" — bereits exportierte Dateien bleiben liegen.

**Nicht** enthalten in v1: Verschlüsselung at rest. Die Datenbank ist Plain-SQLite;
SQLCipher plus Schlüsselverwaltung ist als erstes Ticket nach v1 vorgesehen (siehe §7).

### Offline-First

Alle v1-Funktionen laufen ohne Internet. v1 ist **sidecar-frei und CPU-only**: Die App
treibt `whisper.cpp` und `llama.cpp` direkt als Subprozess an, es gibt kein Python, keinen
Daemon und keinen lokalen Server. Das war ursprünglich anders geplant (Python-Sidecar für
GPU-Inferenz) und wurde nach den Phase-1-Spikes zurückgenommen, weil die nativen Runtimes
den v1-Funktionsumfang auf dem Zielprofil ohne Python tragen — das vereinfacht die
Auslieferung erheblich.

---

## 2. Funktionsumfang v1

Stand M0–M8. Jede Zeile beschreibt, was existiert, mit der technisch relevanten
Eigenschaft dahinter.

**Aufnahme (crash-sicher).**
Ogg/Opus, 16 kHz mono, ~24 kbps, Segmente à 5 Minuten. Das **offene** Segment liegt
währenddessen als **rohes PCM** in `<audioDir>/.scratch/seg_NNNN.pcm` und wird im
Sekundentakt `fsync`t. Rohes PCM hat keinen Container-Zustand: Ein abgeschnittenes Ende
bleibt gültiges Audio, während eine abgebrochene Ogg-Datei ihre letzte Page verliert.
Beim Start werden liegengebliebene Scratch-Dateien finalisiert — jede unter *ihrer
eigenen* Aufnahme-ID, weshalb jede Aufnahme einen eigenen Ordner hat.

**Transkription.**
`whisper.cpp` mit `large-v3-turbo`, deutsch, CPU-only. Eine Warteschlange verarbeitet
Segmente mit persistiertem Versuchszähler, Backoff und Dead-Letter-Zustand; nach einem
Neustart wird die Arbeit fortgesetzt statt neu begonnen. Jeder Satz trägt Zeitstempel,
Confidence und einen `audio_ref` auf Segment plus segment-relativen Offset.

**Transkript lesen und anhören.**
Klick auf einen Satz öffnet die zugehörige Segmentdatei an der richtigen Position
(libmpv über `media_kit`). Unsichere Passagen sind markiert und gezählt.

**Volltextsuche.**
Zwei FTS5-Indizes: `unicode61 remove_diacritics 2` für Wortsuche mit bm25-Ranking und
Snippets, `trigram` für Substring- und Kompositatreffer. Worttreffer stehen immer über
Substringtreffern; Treffer springen über denselben Pfad zur Audiostelle wie das
Transkript.

**Quellenbelegte Zusammenfassung.**
`llama.cpp` mit Qwen2.5-7B-Instruct (Q4_K_M), `temp 0`, GBNF-Grammatik. Map-Reduce über
Abschnitte; chunk-lokale Satznummern werden **im Code** auf globale gehoben, nicht im
Prompt. Der Reduce-Schritt läuft durch dasselbe Grounding-Tor wie die Map-Phase — er
erzeugt neue Modellausgabe und wäre sonst die Hintertür. Abschnitte, deren Modellausgabe
unbrauchbar war, werden als **Fehlstelle** ausgewiesen statt stillschweigend als „keine
Aussagen": Die Grammatik erzwingt mindestens eine Aussage, „null" kann daher keine
ehrliche Antwort sein. Jeder Beleg ist anklickbar bis zur Audiostelle.

**Export.**
Markdown und JSON, beide aus derselben Sammelstruktur. Das Dokument trägt die Vorbehalte
mit: Beleg je Aussage mit Zeitmarke **und** Wortlaut, `[Unklare Passage]`-Marken im
Transkript, verworfene Aussagen mit Grund, Fehlstellen und den Disclosure-Hinweis. Ein
Anker in die App wäre außerhalb der App wertlos. Das JSON hat einen Leseweg zurück,
damit „verlustfrei" prüfbar ist statt behauptet.

**Sicheres Löschen.**
Datenbank samt beider Suchindizes und die Audiodateien der Aufnahmen. Erst Dateien, dann
Datenbank: Schlägt eine Dateilöschung fehl, bleibt der Datensatz sichtbar und der Vorgang
wiederholbar — andernfalls bliebe eine unsichtbare Audiodatei zurück.

---

## 3. Architektur

### Aufbau

Dart-pub-*Workspace* (Monorepo). Abhängigkeiten zeigen immer nach innen:

```
apps/desktop            Flutter-UI + Riverpod-DI (Composition Root)
  ↓
packages/domain         Entitäten, Verträge, Policies, Grounding-Tor   ← framework-frei
packages/common         Result/AppError, IDs, Logging-Contract         ← framework-frei
  ↑
packages/database       Drift/SQLite + FTS5 + Migrationen
packages/audio_engine   Aufnahme, Segmentierung, Recovery
packages/transcription  whisper.cpp-Anbindung, Queue, VAD
packages/ai_engine      llama.cpp-Anbindung, GBNF, Map-Reduce
packages/model_manager  sequenzielles Laden von Whisper/LLM
packages/export         MD/JSON-Export, sicheres Löschen
```

`domain` und `common` sind **framework-frei** (kein Flutter, kein I/O) — das ist durch
einen Import-Lint-Test in beiden Packages erzwungen, nicht nur vereinbart. Alle Engines
liegen hinter Interfaces aus `domain`; ein späterer GPU-Sidecar kann hinter denselben
Verträgen eingesetzt werden, ohne die Anwendungsschicht zu berühren.

Fehlerbehandlung über `Result<T>` mit `AppError{code, userMessage, retryable, details}` —
keine Exceptions für erwartbare Fehler. `details` geht ins Log, nie in die Oberfläche.

### Invarianten
