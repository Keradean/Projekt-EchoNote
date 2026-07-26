# v1 — Ticket-Backlog (Module M0…M7)

> **Kein Code.** Umsetzungsplan für v1, abgeleitet aus den v1-Architektur-Kapiteln und den
> Phase-1-Spikes. Ersetzt den groben M0…M7-Entwurf aus `../mvp-plan.md`. Reihenfolge =
> empfohlene Baureihenfolge. Produktionscode erst nach Freigabe dieses Backlogs (Phase 3).

## Ausgangslage (bereits de-risked durch Spikes)
- **Transkriptions-Qualität/Tempo** (whisper `large-v3-turbo`, CPU) → Spike B ✅
- **Treue Zusammenfassung ohne Halluzination** (llama.cpp 7B) → Spike A ✅
- **Sidecar-Mechanik** validiert, aber für v1 **nicht** benötigt → Spike C ✅
- **Sequenzielles Modell-Laden** als RAM-Notwendigkeit belegt → Spike A/B ✅
- **Noch NICHT gespiket:** die **crash-sichere Langzeit-Aufnahme** (der ursprüngliche
  „SPIKE-2" wurde durch A/B/C ersetzt) → höchstes verbleibendes Integrationsrisiko, siehe M2.

## Legende
Jedes Modul nennt **Ziel**, **Abhängigkeiten** (Kapitel + Vormodule) und ein **testbares
Fertig-Kriterium (DoD)**.

---

## M0 — Projekt-Skelett & Domain-Verträge
- **Ziel:** Monorepo + Packages anlegen (Kap. 15), Domain-Interfaces definieren
  (`AiEngine`, `RecordingController`, `ModelManager`, Repositories, `Exporter`), `Result/
  AppError` (Kap. 06), Riverpod-DI mit Stub-Implementierungen, CI (GitHub Actions).
- **Abhängigkeiten:** Kap. 02, 06, 15 — keine Vormodule.
- **DoD (testbar):**
  - `flutter analyze` + `flutter test` laufen grün in CI.
  - Alle Domain-Interfaces kompilieren; ein Smoke-Test verdrahtet Stub-Impls über DI und
    ruft je Interface eine Methode auf (liefert Stub-Ergebnis).
  - `domain`/`common` haben **keine** Flutter-/I/O-Abhängigkeit (Import-Lint prüft das).

## M1 — Persistenz-Fundament (Plain SQLite)
- **Ziel:** Drift-Schema für v1-Entitäten (Project/Recording/Segment/TranscriptSentence/
  Summary), FTS5-Tabelle, Migrationen, Repository-Impls (Kap. 05).
- **Abhängigkeiten:** Kap. 05 · M0.
- **DoD (testbar):**
  - Integrationstest: Projekt anlegen → Recording/Segmente/Sätze schreiben und lesen
    (Round-Trip identisch).
  - Migrationstest v0→v1 läuft; DB-Backup-vor-Migration greift.
  - FTS5-Query auf eingeseedete Sätze liefert erwartete Treffer inkl. `audio_ref`.

## M2 — Audio-Engine / Aufnahme ✅ **ABGESCHLOSSEN**
> **Abnahme-Ergebnisse:**
> - **Kill-Test (SIGKILL mitten in der Aufnahme):** fertige Segmente intakt, genau ein
>   Scratch übrig, Recovery stellt es her; Verlust im Sekundenbereich. ✅
> - **2-h-Dauerlauf (120 min, 5-min-Segmente, echter libopus-Encoder):** 24 Segmente,
>   **7117 s gemeldet == 7117 s auf Platte** (per `ffprobe` an den echten Opus-Dateien
>   gegengeprüft), **0 Scratch-Reste**, **Peak-RSS konstant 190 MB** über die volle
>   Laufzeit — kein Leck, keine Drift. ✅
> - Echter Mikrofonpfad (ffmpeg→libopus): 4 gültige Segmente, 11899 ms erfasst bei
>   12135 ms Laufzeit. ✅
>
> **Einordnung der 83 s Differenz im Dauerlauf** (7200 s Laufzeit vs. 7117 s Audio):
> Das ist **kein Schreibverlust** — Meldung und Plattenbestand stimmen exakt überein und
> es blieb kein Scratch zurück. Die Differenz ist der Nachlauf der **synthetischen**
> Testquelle (Yield + `sleep` akkumuliert ~1,2 % Drift pro Zyklus). Ein Mikrofon läuft
> auf der Hardware-Clock und driftet so nicht.
>
> **Offenes Restrisiko (vor v1-Abschluss, nicht jetzt):** Der Dauerlauf nutzt die
> Fake-PCM-Quelle — er belegt Schreiblast/fsync/Rollover/RAM, **nicht** die reale
> Mikrofon-Backpressure über Stunden (echter Mic-Pfad bisher nur ~12 s). **Einmal einen
> mittleren echten Mic-Lauf (~20–30 min) fahren.**

- **Ziel:** Mikrofon → PCM → **VAD-Gating** → Opus → 5-min-Segmente, `fsync`/Finalisierung,
  PCM-Ringpuffer, **Crash-Recovery** (Kap. 03, 04, 13). Segment-Rows via M1 persistieren.
- **Abhängigkeiten:** Kap. 03/04/13 · M0, M1.
- **DoD (testbar):**
  - ≥2 h Dauerlauf ohne Verlust; alle Segmente sauber finalisiert (`sha256`, `finalized`).
  - **Kill-Test:** Prozess während der Aufnahme hart beenden → Recovery beim Neustart stellt
    bis auf **wenige Sekunden** wieder her; Aufnahme wiederaufnehmbar.
  - Pause/Resume erzeugt konsistente Segmentgrenzen; Peak-RAM/CPU im FLOOR-Budget.

## M3 — Model-Manager + Transkription ✅ **ABGESCHLOSSEN**
> **Abnahme-Ergebnisse:**
> - **VAD-Wirkung belegt:** 30 s reine Stille → **ohne** VAD erfindet Whisper
>   `" Untertitelung des ZDF, 2020"`, **mit** Silero-VAD **0 Segmente**. ✅
> - **Queue-Wiederaufnahme:** echter SIGKILL mitten in der Transkription → Job überlebt
>   als `inProgress`, wird beim Neustart zurückgeholt (**nicht verloren**) und genau
>   **einmal** neu verarbeitet (`engine.calls == 1`); Teilergebnis wird atomar **ersetzt**,
>   nicht ergänzt. Retry/Backoff→`dead_letter` mit persistiertem Zähler (Schema v2). ✅
> - **ModelManager gemessen:** Whisper **1804 MB**, 7B-LLM **7547 MB**; nach Whisper kein
>   resident Prozess mehr, LLM startet erst danach. Sequenziell 7547 MB + ~3 GB OS/App =
>   **10,6 GB** von 16 GB FLOOR (koresident wären 12,4 GB). ✅
> - **Zusammengesetzter Real-Pfad:** echtes Audio → M2-SegmentWriter (Opus) → DB → Queue →
>   ModelManager → echtes whisper.cpp → persistierte Sätze → FTS-Treffer. ✅
>
> **An der Naht gefunden und behoben:** whisper.cpp liest in diesem Build **kein Opus**
> (miniaudio, kein ffmpeg einkompiliert) — M2 schreibt aber Opus. Alle Unit-Tests waren
> grün, die Pipeline wäre trotzdem gebrochen. `WhisperCliRunner` dekodiert Segmente jetzt
> vor dem Aufruf nach 16 kHz mono WAV.

- **Ziel:** `ModelManager` mit **sequenziellem Laden/Entladen** (Kap. 09); Transcription-
  Engine (whisper.cpp `large-v3-turbo`, CPU) → Sätze mit Zeitstempel/Confidence; Merge;
  **ASR-Guardrails** (VAD, `no_speech`, Wiederholungs-Erkennung, Kap. 11/12). Persistente Queue.
- **Abhängigkeiten:** Kap. 09/11/12 · M1, M2. Nutzt Spike-B-Erkenntnisse.
- **DoD (testbar):**
  - Aufgenommene Segmente werden zu einem Gesamttranskript mit korrekten `audio_ref`s.
  - Wiederholungsschleifen-Testfall (künstlich) wird abgeschnitten + markiert, nicht gespeichert.
  - **VAD-Wirkung belegt (nicht nur Verdrahtung):** eine reine Stille-Passage erzeugt
    **ohne** VAD Phantomtext, **mit** VAD kein Transkript. Nachweis am echten Modell.
  - **Queue-Wiederaufnahme nach Neustart (der harte Teil):** ein Job, der beim Prozesstod
    mitten in `in_progress` stand, ist nach dem Neustart **weder verloren noch läuft er
    doppelt** (Reclaim verwaister Jobs). Zusätzlich: Fehler isolieren je Segment
    (Retry/Backoff → `dead_letter`).
  - **`ModelManager`-Durchsetzung GEMESSEN, nicht behauptet:** echtes Whisper laden →
    transkribieren → entladen mit **belegtem Peak-RSS-Abfall (VmHWM, wie in den Spikes)** →
    erst danach ist ein LLM-Load erlaubt. Das ist die FLOOR-OOM-Absicherung, kein Smoke-Test.

## M4 — Transkript-Ansicht, Audio-Sprung & Markierung
> **Offener Punkt aus M3:** Satz-**Granularität justieren** (`WhisperOptions.maxSegmentChars`
> + `-sow`). Whisper fasste 20 s echtes Audio zu *einem* Satz zusammen. Das zählt **doppelt**:
> zu grob für den Klick-Sprung **und** als Beleg-Einheit für das M6-Source-Grounding.
- **Ziel:** UI: Sätze anzeigen, **Klick → Audio an `audio_ref`**; unsichere Stellen als
  `[Unklare Passage]` hervorheben; Nutzerkorrektur (`edited_by_user`) (Kap. 12).
- **Abhängigkeiten:** Kap. 12 · M3.
- **DoD (testbar):**
  - Widget-/Golden-Test: unsichere vs. sichere Sätze korrekt dargestellt.
  - Klick auf einen Satz positioniert die Audiowiedergabe an der erwarteten Stelle (±Toleranz).
  - Nutzerkorrektur persistiert und überschreibt Confidence-Markierung.

## M5 — Volltextsuche
- **Ziel:** FTS5-Suche über Transkripte in der UI; Treffer → Sprung zur Audiostelle (Kap. 05).
- **Abhängigkeiten:** Kap. 05 · M1, M3, M4.
- **DoD (testbar):**
  - Suche nach bekanntem Begriff liefert die richtigen Sätze, nach Ranking sortiert.
  - Treffer-Klick springt zur Audiostelle (nutzt M4).
  - Umlaut-/Teilwortsuche verhält sich definiert (dokumentierter Tokenizer).

## M6 — Zusammenfassung (7B, eine Stufe)
- **Ziel:** Summary-Engine (llama.cpp 7B, `temp 0`, strenger Prompt) → `summary.md`,
  **treu, Unsicherheit erhalten**; läuft nach Transkription (sequenzielles Laden mit M3)
  (Kap. 11). Anti-Halluzination wird **erzwungen**, nicht nur getestet.
- **Abhängigkeiten:** Kap. 11 · M3. Nutzt Spike-A-Prompt/Setup.
- **DoD (testbar) — Erzwingung zuerst, Regressionstest zusätzlich:**
  - **(a) Source-Grounding erzwungen:** jede Aussage der Zusammenfassung trägt einen
    Transkript-Beleg (Zeitstempel/Satz-Referenz). Belegfreie Aussagen werden nicht
    ausgegeben — ein Grounding-Check nach der Generierung verwirft/markiert sie.
    *Testbar:* jede Summary-Aussage ist auf ≥1 Transkriptsatz rückführbar; der Test
    schlägt fehl, sobald eine belegfreie Aussage erscheint.
  - **(b) `[Unklare Passage HH:MM:SS]` als erzwungenes Ausgabeverhalten:** als
    `is_uncertain` markierte Passagen werden als solche ausgegeben; das Modell darf sie
    nicht auflösen/erfinden. *Testbar:* Transkript mit markierten Unsicherheiten → Summary
    enthält die Markierung und keinen erfundenen Ersatzinhalt.
  - **(c) Halluzinations-Regressionstest** (zusätzlich, angelehnt an Spike A
    `answer_key.md`): keine erfundene Falle (T1–T3), Kernfakten treu → CI-Gate
    (fixe Assertions auf verbotene Strings + Grounding-Prüfung).
  - Whisper ist beim Summary-Lauf entladen (RAM-Assertion).

## M7 — Export, Löschen & Daily-Use-Härtung
- **Ziel:** Export MD/JSON, **sicheres Projekt-Löschen** (Kap. 08); reale Eigennutzung über
  1–2 Wochen, Reibung/Bugs fixen; kleines lokales Diagnose-Panel (JIT Kap. 14).
- **Abhängigkeiten:** Kap. 08 · M4, M5, M6.
- **DoD (testbar):**
  - Export erzeugt gültiges MD **und** JSON (Schema-Check; JSON re-importierbar → identisch).
  - Löschen entfernt DB-Rows **und** Projekt-Ordner; anschließend keine Restreferenzen.
  - **Akzeptanz (Produkt-DoD):** Du nutzt EchoNote selbst regelmäßig für echte Vorlesungen
    und ziehst es dem bisherigen Vorgehen vor.

---

## Abhängigkeitsgraph (kurz)
```
M0 ─┬─ M1 ─┬─ M2 ── M3 ─┬─ M4 ── M5 ─┐
    │      │            └─ M6 ───────┼─ M7
    └──────┘                         │
```

## Empfehlung: Baureihenfolge & erstes „echtes" Modul
**M0 → M1 → M2 zuerst, mit M2 (Audio-Engine) als priorisiertem Risiko-Modul.**

Begründung:
- **M0/M1 sind Fundament** (Verträge + Speicher) und billig — ohne sie schwebt alles.
- **M2 trägt das einzige noch nicht gespikte Kernrisiko:** die crash-sichere Langzeit-
  Aufnahme. Spikes A/B/C haben LLM-Treue, ASR-Qualität und Sidecar geklärt — **nicht** die
  Aufnahme-Robustheit. Alles Downstream (M3–M7) hängt an verlässlichen Segmenten; ein
  Aufnahme-Datenverlust ist der teuerste denkbare Fehler (Prinzip „Zuverlässigkeit").
- Nach M0–M3 existiert die **erste durchgehende vertikale Scheibe** (aufnehmen →
  transkribieren → lesen), an der sich der reale Nutzen früh zeigt.

Konkret vorgeschlagener Start: **M0 + M1 in einem Zug**, dann **M2 mit dem Kill-Test als
Abnahme** — das validiert die Aufnahme-Robustheit als Erstes am echten Code.
