# 01 — Executive Summary (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Produktvision (unverändert)
EchoNote ist eine lokale, datenschutzorientierte KI-Wissensplattform, die Audioaufnahmen
in nachvollziehbares, durchsuchbares Wissen verwandelt. Langfristiges Ziel: verkaufbares
Produkt. Kurzfristig **personal-first** (ein Nutzer, dann Freundin, dann Kind).

## Was v1 liefert
> **„Vorlesung aufnehmen → lokal transkribieren (mit Zeitstempeln + Confidence) →
> unsichere Stellen markieren statt erfinden → volltextsuchen + per Klick zur Audiostelle
> springen → eine belegte Zusammenfassung → lokal speichern, als MD/JSON exportieren oder
> Projekt sicher löschen."**

Alles **offline**, auf **Linux-Desktop**, und **akzeptabel auf dem FLOOR-Profil**
(16 GB RAM, CPU-only). Der Kernnutzen ist Lernen aus eigenen Vorlesungen.

## Drei nicht verhandelbare Prinzipien
1. **Keine Halluzinationen** — Ausgaben nur aus tatsächlichem Transkript; Unsicheres als
   `[Unklare Passage HH:MM:SS]` markieren, nie erfinden.
2. **Privacy-First** — Daten bleiben lokal; kein automatischer Upload.
3. **Offline-First** — alle v1-Funktionen ohne Internet.

## Wichtigste technische Festlegungen für v1
Aus Schritt B, präzisiert durch die Phase-1-Spikes:

| Bereich | v1-Entscheidung | Quelle |
|---------|-----------------|--------|
| Frontend | **Flutter** (Linux-Desktop), `dart:ffi` | B-1 |
| Audio | **Opus** 16 kHz mono, 24–32 kbps, 5-min-Segmente, crash-sicher | B-2 |
| Transkription | **whisper.cpp `large-v3-turbo`** auf CPU (FLOOR) | B-3, Spike B |
| Zusammenfassung | **llama.cpp, 7B-Klasse GGUF** (Qwen2.5-7B-Q4), eine Stufe | B-4, Spike A |
| KI-Ausführung | **sidecar-frei** — native Engines direkt via FFI/Subprozess | B-6, Spike C |
| Modell-Lifecycle | **sequenzielles Laden** (Whisper ↔ LLM nie koresident) | Spike A/B |
| Datenbank | **Plain SQLite (Drift) + FTS5** — *ohne* Verschlüsselung in v1 | B-5, Scope |
| Suche | FTS5-Volltext | B-5 |
| Export | Markdown + JSON; sicheres Projekt-Löschen | Scope |

## Architektur in einem Satz (v1)
Eine **einzelne Flutter-Anwendung** über einer schlanken **Clean-Architecture**-Schichtung,
die die **nativen Engines whisper.cpp und llama.cpp direkt** (FFI/Subprozess, CPU-only)
ansteuert, ihre Modelle **sequenziell** lädt und alle Daten in **einer Plain-SQLite-Datei**
(+ Projekt-Ordner für Audio/Export) hält — **kein Python-Sidecar, keine Cloud**.

## Durch Spikes bestätigt (kurz)
- **7B-LLM fasst treu zusammen und wahrt Unsicherheit** (3B halluziniert → raus).
- **`large-v3-turbo` transkribiert deutsches Fachvokabular gut**, `small` verstümmelt +
  schleift → nur Notfall-Fallback. Beide auf CPU **schneller als Echtzeit**.
- **Sidecar-Mechanik funktioniert**, ist aber für v1 auf CPU **nicht nötig** → entfällt.
- **RAM zwingt zu sequenziellem Laden** (7B ~7,9 GB + Whisper ~2 GB > sicheres 16-GB-Budget).

## Bewusst verschoben (nicht in v1)
- **v1.1:** Verschlüsselung at rest (SQLCipher) + Schlüsselverwaltung — als *erstes*
  Folge-Ticket.
- **v2:** mehrstufige Zusammenfassung, RAG-Chat, Karteikarten/Quiz, Knowledge Extraction,
  Kalender, Diarization, Kapitel, OCR, PDF/DOCX-Export, **Python-Sidecar + GPU-faster-whisper**.
- **Später:** Mobile, Windows/Packaging, Sync/Cloud, Team, Web, REST/CLI/MCP.

## Verweise
Vollständiger Scope: `00-MVP-SCOPE.md` · Technologiebegründungen: `B-technologieentscheidungen.md`
· Validierung: `spikes/PHASE-1-SUMMARY.md`, `REPORT-A/B/C-*.md`.
