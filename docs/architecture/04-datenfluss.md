# 04 — Datenfluss (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## End-to-End-Überblick (v1)
```
Mikrofon
   │  PCM (16 kHz mono) — LÜCKENLOS, kein VAD (Zeitachse bleibt exakt)
   ▼
Opus-Encoder ──▶ Segment part_NNN.opus (5 min, fsync, finalisiert) ──▶ Projektordner /audio
   │
   ▼
Transkriptions-Queue  (persistent, entkoppelt von der Aufnahme)
   │
   ▼
VAD-Gating  (Sprache vs. Stille — Anti-Halluzination, unmittelbar vor Whisper)
   │
   ▼   [ModelManager: Whisper large-v3-turbo geladen]
Transcription-Engine (whisper.cpp, CPU)
   │  Sätze: text, start_ms, end_ms, confidence, audio_ref
   ▼
Quality-Engine  (Confidence < Schwelle → is_uncertain → [Unklare Passage])
   ▼
Persistenz (Plain SQLite / Drift)  ──▶  FTS5-Index (Volltext über Sätze)
   │
   │   [ModelManager: Whisper ENTLADEN → LLM 7B geladen]
   ▼
Summary-Engine (llama.cpp, CPU)  ──▶ summary.md  (treu, Unsicherheit erhalten)
   │
   ▼
UI: Transkript + Sprung zur Audiostelle · Volltextsuche · Export (MD/JSON) / sicheres Löschen
```

## Wesentliche Eigenschaften
1. **Aufnahme entkoppelt.** Die Transkription liest fertige, `fsync`te Segmente aus einer
   persistenten Queue. Absturz der Transkription/Zusammenfassung gefährdet nie die Aufnahme.
2. **VAD sitzt vor Whisper, nicht vor dem Encoder** (präzisiert in M2). Würde bereits die
   Aufnahme Stille verwerfen, wäre die Zeitachse verzerrt — und damit `audio_ref`, der
   Sprung zur Originalstelle und das M6-Source-Grounding. Deshalb: **lückenlos aufnehmen**,
   VAD erst unmittelbar vor dem Whisper-Aufruf (dort erfüllt es seinen Zweck gegen
   Halluzinationen auf Stille).
3. **Sequenzielles Modell-Laden** (Spike A/B): Whisper und LLM sind nie gleichzeitig
   resident. Der natürliche Ablauf (erst alle Segmente transkribieren, dann zusammenfassen)
   macht das kostenlos möglich.
4. **Rückverfolgbarkeit durchgängig.** `audio_ref` (Segment + Offset) hängt an jedem Satz →
   Sprung zur Originalstelle jederzeit.
5. **Confidence propagiert.** Satz-Confidence steuert die Markierung und schützt die
   Zusammenfassung vor dem Behandeln unsicherer Passagen als Fakt.
6. **Nichts geht verloren.** Nicht transkribierte Segmente bleiben `pending` und werden auch
   nach App-Neustart nachgeholt.

## Zustände einer Aufnahme
```
idle → recording → (paused ⇄ recording) → stopping → finalizing → done
                         │                                   │
                         └── crash ──▶ recovering ───────────┘
```

## Zustände je Segment (Transkription)
```
pending → in_progress → transcribed → quality_checked → indexed
                    │
                    └── failed → retry(backoff) → (transcribed | dead_letter)
```

## Zeitpunkt der Zusammenfassung
Die Zusammenfassung ist ein **separater, nachgelagerter** Schritt (nach vollständiger
Transkription eines Projekts), damit das LLM erst geladen wird, wenn Whisper entladen ist.
Sie kann vom Nutzer angestoßen oder automatisch nach Abschluss der Transkription laufen.

## v1-Reduktionen (gegenüber Vollausbau)
- **Kein** Embedding-/Vektor-Schritt (RAG = v2), **keine** Knowledge-Extraction, **keine**
  Kapitel/Diarization, **kein** OCR-Zweig, **kein** Sync.
- Streaming: Transkriptsätze werden inkrementell in die DB geschrieben und in der UI
  angezeigt, sobald ein Segment fertig ist (nahezu live, aber async).
