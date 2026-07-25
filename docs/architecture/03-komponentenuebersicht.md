# 03 — Komponentenübersicht (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

v1 besteht aus wenigen, klar umrissenen Komponenten hinter Domain-Interfaces. Jede ist
austauschbar; keine enthält Features außerhalb des v1-Scopes.

## Audio-Engine
- **Aufgabe:** Mikrofon-Capture → Opus-Encoding → segmentierte, crash-sichere Speicherung
  (auch mehrstündig).
- **Pipeline:** Mikrofon → PCM (16 kHz mono) → **VAD-Gating** → Opus-Encoder →
  Segment `part_NNN.opus` (5 min) → `fsync` + Finalisierung.
- **Robustheit:** PCM-Ringpuffer für das offene Segment; Recovery nach Absturz (Kap. 13).
- **Schnittstelle:** `RecordingController` (start/pause/resume/stop, Status-Stream).
- **v1-Reduktion:** VAD-Gating ja (nötig gegen Halluzination); **Noise Reduction /
  Loudness-Normalisierung: nicht in v1**.

## Transcription-Engine
- **Aufgabe:** Segmente → Transkriptsätze mit `text, start_ms, end_ms, confidence,
  audio_ref`; anschließend zeitrichtiger Merge zum Gesamttranskript.
- **Backend (v1):** **whisper.cpp `large-v3-turbo`**, CPU-only, `-l de` (Spike B).
- **Anti-Halluzinations-Guardrails (Pflicht):** VAD-Gate vorgeschaltet,
  `no_speech`-/Logprob-Schwellen, **Wiederholungs-Schleifen-Behandlung** (die
  small-Schleife aus Spike B zeigt die Notwendigkeit).
- **Schnittstelle:** `AiEngine.transcribe(...) → Stream<TranscriptSentence>`.

## Quality-Engine (v1-Grundset)
- **Aufgabe:** Confidence aggregieren; Sätze unter Schwelle als `is_uncertain` markieren →
  Anzeige als `[Unklare Passage HH:MM:SS]`.
- **v1-Reduktion:** nur Confidence-basierte Markierung. **Erweiterte Marker** (Fachbegriffe,
  Zahlen, Formeln, mehrere Sprecher …) sind **v2**.
- **Regel:** Downstream (Zusammenfassung) behandelt unsichere Passagen nicht als Fakt.

## Summary-Engine
- **Aufgabe:** eine transkriptbasierte Zusammenfassung (eine Stufe), **treu** und mit
  **erhaltener Unsicherheit** (kein Erfinden).
- **Backend (v1):** **llama.cpp, 7B-Klasse GGUF** (Qwen2.5-7B-Q4), CPU-only,
  strenger System-Prompt + `temp 0` (Spike A: reicht für Treue).
- **Schnittstelle:** `AiEngine.summarize(...) → Summary`.
- **v1-Reduktion:** genau **eine** Stufe. Mehrstufig (Kurz/Mittel/…/Prüfung) ist **v2**.

## Persistenz & Suche
- **Aufgabe:** strukturierte Daten + Volltextindex in **einer Plain-SQLite-Datei**
  (Drift + FTS5). *Ohne* Verschlüsselung in v1 (SQLCipher = v1.1).
- **Suche:** FTS5-Volltext über Transkriptsätze; Treffer → Sprung zur Audiostelle.
- **Schnittstelle:** `ProjectRepository`, `TranscriptRepository`.
- **v1-Reduktion:** **kein sqlite-vec / keine Vektorsuche** (gehört zu RAG = v2).

## Export- & Lösch-Funktion
- **Aufgabe:** Export als **Markdown + JSON**; **sicheres Löschen** eines Projekts
  (DB-Datensätze + Projekt-Ordner).
- **v1-Reduktion:** **kein PDF/DOCX/HTML** (v2).

## Model-Manager
- **Aufgabe:** einfache Hardware-Erkennung; **sequenzielles Laden/Entladen** der Modelle
  (Whisper ↔ LLM nie koresident, Spike A/B); Pfad-/Integritätsprüfung.
- **Schnittstelle:** `ModelManager` (load/unload, aktives Modell).
- **v1-Reduktion:** feste v1-Modelle; komfortable Download-/Auswahl-**UI** ist v2.

## Zusammenspiel (v1)
```
Audio-Engine → [Segmente in Queue]
   → ModelManager: Whisper laden → Transcription-Engine → Quality-Engine (Markierung)
   → Persistenz (SQLite + FTS5-Index)
   → ModelManager: Whisper entladen → LLM laden → Summary-Engine → summary.md
Transkript+Suche → UI (Sprung zur Audiostelle) · Export (MD/JSON) / sicheres Löschen
```

## Ausdrücklich NICHT in v1 (nur zur Klarheit)
Kein RAG-/Chat, keine Karteikarten/Quiz, keine Knowledge-Extraction, kein Kalender,
keine Diarization, keine Kapitelerkennung, kein OCR, **kein Python-Sidecar**, kein Sync,
kein Mobile/Windows. Diese sind in `00-MVP-SCOPE.md` v2/später zugeordnet.
