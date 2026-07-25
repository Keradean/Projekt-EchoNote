# 07 — Modulbeschreibung

Monorepo aus Dart-Packages (Flutter-Apps + geteilte Packages) und einem Python-Package
für den Desktop-Sidecar. Jedes Package hat eine klar umrissene Verantwortung, eine
öffentliche Schnittstelle und minimale Abhängigkeiten (Abhängigkeiten nur „nach innen“).

## Packages (Dart)

| Package | Verantwortung | Hängt ab von | Öffentliche Schnittstelle |
|---------|---------------|--------------|---------------------------|
| `common` | Value Objects, Result/Error-Typen, Zeit/Confidence-Utilities, Logging-Contracts | – | Basis-Typen |
| `domain` | Entitäten, Repository-/Engine-Interfaces, Policies (Confidence-Schwellen) | `common` | Interfaces, Entitäten |
| `database` | Drift-Schema, DAOs, FTS5, sqlite-vec, SQLCipher, Migrationen | `common`, `domain` | `…Repository`-Impl. |
| `audio_engine` | Capture, Vorverarbeitung, Opus-Encoding, Segmentierung, Recovery | `common`, `domain` | `RecordingController` |
| `transcription` | `AiGateway`-Transkription (Sidecar+FFI), Segment-Merge | `common`, `domain` | `TranscriptionEngine` |
| `ai_engine` | LLM/Embeddings/Extraction/RAG (Sidecar+FFI), Prompt-Policies | `common`, `domain`, `database` | `AiGateway`-Teile |
| `ocr` | Bild/PDF→Text/LaTeX | `common`, `domain` | `OcrEngine` |
| `export` | MD/PDF/DOCX/HTML/JSON-Renderer | `common`, `domain` | `Exporter` |
| `sync` | dateibasierter E2E-Sync, Konfliktlösung | `common`, `domain` | `SyncEngine` |
| `model_manager` | Hardware-Erkennung, Modell-Download/-Auswahl, Integrität | `common`, `domain` | `ModelManager` |
| `ui` | geteilte Widgets, Theme, Golden-Test-Basis | `common`, `domain` | Widgets |

## Apps

| App | Zweck | Besonderheit |
|-----|-------|--------------|
| `apps/mobile` | Android/iOS | FFI-Pfad, kleinere Modelle, Vordergrund-Service für Aufnahme |
| `apps/desktop` | Windows/Linux | Startet/verwaltet Python-Sidecar, GPU-Pfad, Speicherort-Wahl |

Beide Apps komponieren dieselben Packages; nur die `AiGateway`-Implementierung und
Plattform-Integrationen (Hintergrund-Audio, Dateiauswahl) unterscheiden sich.

## Sidecar (Python)

| Modul | Verantwortung |
|-------|---------------|
| `sidecar/api` | FastAPI-App, Auth, Streaming, Health |
| `sidecar/asr` | faster-whisper, VAD-Gate, Word-Timestamps, Confidence |
| `sidecar/diarization` | Speaker-Diarization (optional) |
| `sidecar/llm` | llama.cpp-Anbindung (Zusammenfassung/Extraction/RAG) |
| `sidecar/ocr` | OCR/Formelerkennung |
| `sidecar/models` | Laden/Cachen/Umschalten der Modelle |

## Abhängigkeitsregeln (verbindlich)
- `domain` und `common` sind **framework-frei** (kein Flutter, kein I/O).
- Nichts hängt von den Apps ab; die Apps hängen von Packages ab.
- Engines werden **nur über Interfaces** aus `domain` genutzt → Austauschbarkeit.
- Der Sidecar ist über die Sidecar-API entkoppelt; die Dart-Seite kennt keine
  Python-Interna.
