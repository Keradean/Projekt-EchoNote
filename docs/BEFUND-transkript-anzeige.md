# Befund — „Transkription ergibt kein Transkript" (30.07.2026)

> **Status: behoben** (Anzeige-Teil, 31.07.2026 — siehe „Was daraus folgt" am Ende);
> **offen bleibt die VAD-Schwelle**, die bewusst nicht in demselben Schritt angefasst
> wurde. Der Befund bleibt stehen, weil die Messungen darin die Grundlage für das
> Justieren sind. Auslöser: erster echter Gebrauch — eine ~9-min-Aufnahme
> (Dokumentation über das Handy-Mikrofon aufgenommen) zeigte nach „Transkription starten"
> kein Transkript.

## Ergebnis: Fall (c) — erzeugt und gespeichert, aber nicht angezeigt

Das Transkript **existiert vollständig**. Geprüft an `~/EchoNote/echonote.sqlite`:

| Aufnahme | Dauer | Segmente | Status | Sätze |
|---|---|---|---|---|
| 22:39 | 61 s | 1 | transcribed | 14 |
| **22:56 (die Doku)** | **539 s** | **2** | **transcribed** | **102** |
| 23:10 (geflüstert) | 76 s | 1 | transcribed | 4 |
| 23:12 | 65 s | 1 | transcribed | 17 |

Inhaltlich sauber (*„der Apollo 17 Crew aus einer Distanz von 29.000 Kilometern."* …
*„Eine Expedition der NOAA Ocean Exploration…"* bei 537 s), Zeitachse lückenlos über
beide Segmente, `transcription_attempts = 0` überall.

**Nicht die Ursache:** kein Absturz (kein Whisper-Fehler im Log, kein Retry, kein
Dead-Letter) und keine Verwerfung auf Segmentebene (5 rein, 5 verarbeitet).

## Ursache

`~/EchoNote/echonote.log` enthält **sechsmal**:

```
Unhandled Exception: Bad state: Cannot use "ref" after the widget was disposed.
#2  _TranscriptPageState.build.<anonymous closure> (transcript_page.dart:215)
```

Zeile 215 ist `ref.invalidate(transcriptProvider(widget.recordingId))` unmittelbar nach
`await run()` im Transkriptions-Knopf.

1. Der Lauf dauert lange und meldet **nichts**: letztes Segment geschrieben **23:05:20**,
   letzter DB-Schreibvorgang **23:18:29** — über **13 Minuten** ohne Rückmeldung. Die
   Start-Snackbar verschwindet nach Sekunden.
2. Wer in dieser Zeit die Seite verlässt, tötet den Callback: `ref.invalidate` wirft,
   **bevor** die Fertig-Meldung erscheint. Deshalb weder Erfolgsmeldung noch
   Aktualisierung.
3. `transcriptProvider` hat **kein `autoDispose`** → das leere Ergebnis von vorher bleibt
   für die gesamte Programmlaufzeit gecacht. Beim Zurückkehren steht weiterhin „Noch kein
   Transkript vorhanden", obwohl die Sätze in der Datenbank liegen.
4. **Verschärfung:** `runTranscriptionProvider` verarbeitet **alle** offenen Segmente
   global (`queue.drain()`), invalidiert wird aber nur **eine** Aufnahme-ID. Die
   Transkripte der übrigen Aufnahmen bleiben ebenfalls unsichtbar — bis zum Neustart.

## Nebenbefund VAD (gehört zu Punkt 3, Diagnose-Panel)

Gegenprobe an **derselben Datei**, identische Whisper-Parameter, nur VAD an/aus:

| Lauf | Ergebnis |
|---|---|
| **mit VAD** | 4 Fragmente: *„Das krebt mir vor, dass du sofort erst derselben"* … |
| **ohne VAD** | 17 Sätze, vollständig verständlich: *„Okay, das ist ein Flüster-Skript. Mal schauen, ob es den Transkript ergibt…"* |

Rund drei Viertel des Inhalts fällt weg. Gemessene Pegel (`ffmpeg volumedetect`,
mean_volume): Doku **−47,3 dB** (kommt durch), Flüstern **−56,5 dB** (wird gefiltert).

**Die VAD-Schwelle ist bei leisem Material zu scharf.** Sie existiert aber gegen
Stille-Phantome (M3, gemessene Wirkung) — beim Justieren muss **beides** gemessen werden,
sonst tauscht man den einen Fehler gegen den anderen. Nicht blind lockern.

## Was daraus folgt

**Umgesetzt (31.07.2026, siehe M9 in `architecture/v1-backlog.md`):**

- Der Laufzustand liegt jetzt in `transcriptionRunProvider` auf App-Ebene, **nicht im
  Seiten-State**. Der Lauf überlebt den Seitenwechsel, wartet selbst auf sein Ergebnis und
  frischt selbst auf — das Widget zeigt nur noch an. Damit entfällt die entsorgte
  `ref`-Fortsetzung, statt sie abzufangen.
- Aufgefrischt wird für **alle** Aufnahmen des Laufs (`QueueRunResult.affectedRecordings`),
  nicht nur für die geöffnete. `transcriptProvider` ist zusätzlich `autoDispose`.
- Die Fertig-Meldung bleibt stehen, bis sie zur Kenntnis genommen wird.
- Das Diagnose-Panel zeigt „Audio rein / als Sprache erkannt" samt Anteil — die
  4-vs-17-Messung war seine Vorlage.

**Offen — bewusst als eigener Schritt:**

- **Die VAD-Schwelle ist unverändert.** Justieren darf nur, wer beide Fehlerrichtungen
  misst: weggefiltertes Flüstern (**−56,5 dB**, hier drei Viertel Verlust) *und*
  Phantomtext auf Stille (M3, gemessene Wirkung). Das Panel macht die erste Richtung
  jetzt sichtbar; die zweite braucht einen Stille-Gegentest im selben Lauf.
