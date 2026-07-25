# EchoNote — Fokussierter MVP-Plan (Personal-First)

> **Kein Code in diesem Dokument.** Es definiert Zielnutzer, MVP-Schnitt, die zwei
> zuerst zu klärenden Spikes und ein geordnetes Ticket-Backlog. Basis: die
> Architektur in `docs/architecture/` und die freigegebenen Entscheidungen (Schritt B).

## 1. Realität & Zielnutzer

| Stufe | Nutzer | Zweck |
|-------|--------|-------|
| Jetzt | **Du selbst** | Vorlesungen aufnehmen, transkribieren, damit lernen |
| Danach | **Deine Freundin** | zweiter echter Nutzer, erstes „funktioniert es auch für andere?" |
| Danach | **Der Kleine** | dritter Nutzer — sofern nicht bis dahin schon Produkt |
| Später | **Verkauf als Produkt** | eigener Trigger-Punkt, s. Abschnitt 5 |

**Konsequenz für den MVP:** Es wird für **einen realen Menschen auf einem Linux-Desktop
mit GPU** gebaut. Alles, was nur für „viele Nutzer / andere Plattformen" nötig wäre,
ist bewusst **verschoben** — nicht gestrichen, nur später (die Architektur trägt es).

### Was das konkret verschiebt
- **Mobile (Android/iOS)** → Produkt-Phase. (Du nimmst zunächst am Desktop auf, oder
  nimmst mit dem Handy roh auf und transkribierst am Desktop.)
- **Windows-Support & Cross-OS-Packaging (PyInstaller)** → Produkt-Phase. Auf deinem
  Rechner läuft der Python-Sidecar in der Dev-Umgebung, kein Installer nötig.
- **Sync, Team, Cloud, Plugins, MCP** → Enterprise-Phase.

---

## 2. MVP-Definition — der eine Kernloop

> **„Vorlesung aufnehmen → sauberes Transkript → durchsuchen → per Klick zur
> Audiostelle springen → knappe, belegte Zusammenfassung zum Lernen."**

Das ist der kleinste Umfang, der dir beim Lernen *wirklich* hilft. Mehr nicht.

### Drin (MVP)
- Aufnahme (Opus, 5-min-Segmente, crash-sicher) — auch mehrstündig
- Lokale Transkription (faster-whisper auf GPU) mit Zeitstempeln + Confidence
- Transkript-Ansicht: Klick auf Satz → Audio springt an die Stelle
- Volltextsuche über das Transkript (FTS5)
- Unsichere Stellen markiert (`[Unklare Passage]`)
- Eine **transkriptbasierte Zusammenfassung** (eine Stufe, z. B. „Mittel") — das ist
  der eigentliche Lern-Mehrwert gegenüber einem reinen Recorder
- Speicherung als Projekt-Ordner + verschlüsselte DB (SQLCipher)

### Bewusst NICHT im MVP
- Kein RAG-Chat, keine Karteikarten/Quiz, kein OCR
- Keine Diarization (Sprechererkennung)
- Keine Kapitelerkennung
- Kein Sync, keine Cloud, kein Export nach PDF/DOCX (JSON/MD reicht)
- Kein Mobile, kein Windows, kein Installer

> Diese Features sind gut und geplant (Kap. 16) — aber jedes davon *vor* einem
> funktionierenden Kernloop zu bauen, ist genau die Falle, die das Projekt bremsen würde.

---

## 3. Zuerst: zwei Spikes (Wegwerf-Code, nur Erkenntnis)

Diese beiden Fragen entscheiden, ob der MVP überhaupt Sinn ergibt. **Bevor** irgendetwas
„richtig" gebaut wird, je 1–2 Tage investieren. Ergebnis ist eine Notiz mit Zahlen,
kein Produktionscode.

### SPIKE-1 — Transkriptionsqualität auf *deinem* Material
- **Frage:** Liefert faster-whisper (large-v3-turbo) auf deiner GPU ein für *deine*
  Vorlesungen (Sprache, Fachbegriffe, Raumakustik) brauchbares Transkript — schnell genug?
- **Vorgehen:** 1 echte Vorlesungsaufnahme (60–90 min, deutsch) durch faster-whisper mit
  Word-Timestamps + Logprobs jagen. Varianten: `large-v3-turbo` vs. `large-v3`, mit/ohne VAD.
- **Messen:** Echtzeit-Faktor (x-mal schneller als Aufnahmedauer), gefühlte Fehlerrate bei
  Fachbegriffen/Zahlen, Verhalten bei Stille (halluziniert es?).
- **Erfolg:** Transkript ist ohne größere Nacharbeit zum Lernen nutzbar; Confidence
  markiert die wirklich schlechten Stellen zuverlässig.
- **Falls nein:** Modellgröße/Parameter anpassen, oder Erwartung an Fachbegriffe senken
  (Glossar-Feature später), bevor gebaut wird.

### SPIKE-2 — Langzeitaufnahme-Zuverlässigkeit
- **Frage:** Kann kontinuierlich mehrere Stunden aufgenommen werden, ohne Verlust — und
  übersteht ein harter Absturz die Aufnahme?
- **Vorgehen:** Aufnahmepfad prototypisch (Opus, 5-min-Segmente, `fsync`/Finalisierung,
  PCM-Ringpuffer für das offene Segment). 2–3 h laufen lassen; mittendrin Prozess hart killen.
- **Messen:** entstehen alle Segmente sauber? Wie viel geht beim Kill verloren (Ziel:
  Sekunden, nicht ein Segment)? Speicher-/CPU-Last über die Zeit.
- **Erfolg:** Recovery stellt die Aufnahme bis auf wenige Sekunden wieder her.
- **Falls nein:** Segmentgröße/`fsync`-Strategie anpassen (Kap. 13), bevor gebaut wird.

> **Verschobene Spikes** (erst wenn es Richtung Produkt geht): Cross-OS-Sidecar-Packaging,
> whisper.cpp-Qualität/Speed auf einem echten Mittelklasse-Handy.

---

## 4. Ticket-Backlog (geordnet)

Reihenfolge = Umsetzungsreihenfolge. Erst nach SPIKE-1 & SPIKE-2. Weiterhin gilt:
Produktionscode erst, wenn pro Ticket Datenmodell/Schnittstellen klar sind (Briefing-Regel).

| ID | Titel | Ziel / Akzeptanz | Abhängt von |
|----|-------|------------------|-------------|
| **SPIKE-1** | ASR-Qualität | Notiz mit Zahlen: nutzbar ja/nein, gewählte Parameter | – |
| **SPIKE-2** | Aufnahme-Robustheit | Notiz: Verlust bei Kill < wenige Sek., Params fix | – |
| **M0** | Projekt-Skelett | Monorepo-Grundgerüst (`apps/desktop`, `packages/{common,domain,database,audio_engine,transcription}`), CI-Lauf grün, leere Interfaces aus Kap. 06/07 | Spikes |
| **M1** | Aufnahme end-to-end | Vorlesung aufnehmen → Opus-Segmente im Projektordner, Pause/Resume, Recovery nach Absturz (Ergebnis aus SPIKE-2 verbaut) | M0 |
| **M2** | Persistenz | Drift + SQLCipher; Datenmodell für Project/Recording/Segment/TranscriptSentence (Kap. 05); Migrationen | M0 |
| **M3** | Transkription | Segment → Sätze mit Zeit/Confidence via faster-whisper-Sidecar (loopback, token-auth); Merge zum Gesamttranskript; Streaming in die DB | M1, M2 |
| **M4** | Transkript-Ansicht + Audio-Sprung | Sätze anzeigen, Klick → Audio an `audio_ref`; unsichere Stellen markiert | M3 |
| **M5** | Volltextsuche | FTS5-Suche über Transkripte, Treffer → Sprung zur Stelle | M2, M3 |
| **M6** | Zusammenfassung (1 Stufe) | Transkriptbasierte Zusammenfassung via llama.cpp; strikt belegt; `summary.md` | M3 |
| **M7** | „Daily-Use"-Härtung | echte Nutzung durch dich über 1–2 Wochen; Bugs/Reibung fixen; kleines Diagnose-Panel (Kap. 14) | M4, M5, M6 |

**Definition of Done für den MVP:** Du nutzt EchoNote **selbst** regelmäßig für echte
Vorlesungen und ziehst dem bisherigen Vorgehen (Handy-Recorder + Nachtippen) klar vor.

---

## 5. Wann es „Produkt" wird — Trigger, nicht Zeitplan

Erst breiter werden, wenn der Kernloop *dich* täglich trägt. Dann in dieser Reihenfolge:

1. **Zweiter Nutzer (Freundin):** zeigt, was ohne dich als „Betreiber" fehlt
   (Onboarding, Speicherort-Wahl, Fehlermeldungen). Noch kein Mobile nötig.
2. **Lern-Features:** Karteikarten/Quiz, mehrstufige Zusammenfassung, RAG-Chat — jetzt
   lohnt sich der Aufwand, weil der Kern steht.
3. **Windows + Packaging-Spike:** sobald jemand außerhalb deines Linux-Rechners es
   installieren soll.
4. **Mobile-Spike (whisper.cpp):** sobald „unterwegs aufnehmen & lokal transkribieren"
   ein echtes Bedürfnis ist.
5. **Sync/Backend, dann Verkauf:** zuletzt, hinter den bereits geplanten Abstraktionen
   (Kap. 10/19).

---

## Nächster Schritt
Wenn das passt: Ich kann **SPIKE-1 und SPIKE-2 als konkrete, ausführbare Prüf-Skripte**
ausformulieren (was genau laufen lassen, welche Zahlen notieren) — das ist die erste
Stelle, an der bewusst etwas Code entsteht, aber nur als Wegwerf-Messung, nicht als Produkt.
