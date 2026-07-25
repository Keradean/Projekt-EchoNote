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

## M2 — Audio-Engine / Aufnahme  *(höchstes Restrisiko)*
- **Ziel:** Mikrofon → PCM → **VAD-Gating** → Opus → 5-min-Segmente, `fsync`/Finalisierung,
  PCM-Ringpuffer, **Crash-Recovery** (Kap. 03, 04, 13). Segment-Rows via M1 persistieren.
- **Abhängigkeiten:** Kap. 03/04/13 · M0, M1.
- **DoD (testbar):**
  - ≥2 h Dauerlauf ohne Verlust; alle Segmente sauber finalisiert (`sha256`, `finalized`).
  - **Kill-Test:** Prozess während der Aufnahme hart beenden → Recovery beim Neustart stellt
    bis auf **wenige Sekunden** wieder her; Aufnahme wiederaufnehmbar.
  - Pause/Resume erzeugt konsistente Segmentgrenzen; Peak-RAM/CPU im FLOOR-Budget.

## M3 — Model-Manager + Transkription
- **Ziel:** `ModelManager` mit **sequenziellem Laden/Entladen** (Kap. 09); Transcription-
  Engine (whisper.cpp `large-v3-turbo`, CPU) → Sätze mit Zeitstempel/Confidence; Merge;
  **ASR-Guardrails** (VAD, `no_speech`, Wiederholungs-Erkennung, Kap. 11/12). Persistente Queue.
- **Abhängigkeiten:** Kap. 09/11/12 · M1, M2. Nutzt Spike-B-Erkenntnisse.
- **DoD (testbar):**
  - Aufgenommene Segmente werden zu einem Gesamttranskript mit korrekten `audio_ref`s.
  - Wiederholungsschleifen-Testfall (künstlich) wird abgeschnitten + markiert, nicht gespeichert.
  - Queue ist wiederaufnehmbar (App-Neustart → `pending` wird nachgeholt); Fehler isolieren
    je Segment (Retry/Backoff → `dead_letter`).
  - `ModelManager` hält nie zwei große Modelle koresident (Peak-RAM-Assertion).

## M4 — Transkript-Ansicht, Audio-Sprung & Markierung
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
