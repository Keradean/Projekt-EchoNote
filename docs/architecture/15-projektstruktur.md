# 15 — Projektstruktur (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Monorepo — aber v1-schlank
Ein Monorepo hält die App und die geteilten Dart-Packages in einem versionierten Ganzen
(atomare Änderungen, eine CI, geteilte Domain-Typen). In v1 wird nur der **Teil angelegt,
den der Kernloop braucht** — kein Sidecar-Backend, keine Sync-/OCR-Packages.

## Struktur (v1)
```
echonote/
├── apps/
│   └── desktop/                # Flutter (Linux) — einzige v1-App, CPU-only
│
├── packages/
│   ├── common/                 # Result/Error, Value Objects, Logging-Contracts
│   ├── domain/                 # Entitäten, Interfaces, Policies (Anti-Halluzination) — framework-frei
│   ├── database/               # Drift + FTS5 (Plain SQLite) — Repos, Migrationen
│   ├── audio_engine/           # Capture, VAD, Opus, Segmentierung, Recovery
│   ├── transcription/          # whisper.cpp-Anbindung (FFI/Subprozess), Merge
│   ├── ai_engine/              # NativeAiEngine (llama.cpp), Summary; AiEngine-Impl.
│   ├── model_manager/          # Hardware-Erkennung, sequenzielles Laden/Entladen, Integrität
│   ├── export/                 # Markdown/JSON, sicheres Löschen
│   └── ui/                     # geteilte Widgets, Theme
│
├── models/                     # Modell-Manifeste + Checksums (NICHT die Gewichte)
├── docs/architecture/          # diese Dokumentation
└── scripts/                    # Build/Native-Bindings/Modell-Tools
```

## Verantwortung je Package (v1)
| Package | Verantwortung | Hängt ab von |
|---------|---------------|--------------|
| `common` | Basis-Typen, Result/Error, Logging-Contracts | – |
| `domain` | Fachmodell, Interfaces (`AiEngine`, Repos, `ModelManager`), Policies | `common` |
| `database` | Plain-SQLite/Drift, FTS5, DAOs, Migrationen | `common`, `domain` |
| `audio_engine` | Aufnahme, VAD, Opus, Segmentierung, Crash-Recovery | `common`, `domain` |
| `transcription` | whisper.cpp-Ansteuerung, Satz-Merge | `common`, `domain` |
| `ai_engine` | llama.cpp-Zusammenfassung, `NativeAiEngine` | `common`, `domain` |
| `model_manager` | Modellwahl + sequenzielles Lifecycle | `common`, `domain` |
| `export` | MD/JSON-Export, sicheres Löschen | `common`, `domain` |
| `ui` | Widgets/Theme | `common`, `domain` |

## Regeln
- `domain` und `common` bleiben **framework-frei** (kein Flutter, kein I/O).
- Die App hängt von Packages ab, nie umgekehrt; Engines nur über `domain`-Interfaces.
- **Native Bibliotheken** (whisper.cpp/llama.cpp) sind Build-/Bundling-Artefakte, liegen
  **nicht** im Repo; `models/` enthält nur Manifeste/Checksums, nicht die Gewichte.

## Bewusst NICHT in v1
`backend/sidecar` (v2), `sync/`, `ocr/`, `ai_engine`-RAG/Embeddings (v2). Diese Packages
werden additiv ergänzt, ohne die v1-Struktur umzubauen.
