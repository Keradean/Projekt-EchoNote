# 02 — Technische Gesamtarchitektur (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Leitidee: Clean Architecture, aber v1-schlank
Abhängigkeiten zeigen **immer nach innen** (Richtung Domain). Der fachliche Kern
(`domain`) bleibt framework- und infrastrukturfrei, damit austauschbare Technik
(Modelle, später Sidecar/GPU) die Fachlogik nicht berührt. In v1 wird die Schichtung
bewusst **minimal** gehalten — nur so viel Struktur, wie der Kernloop braucht.

## Schichtenmodell (v1)
```
┌───────────────────────────────────────────────┐
│ Presentation (Flutter UI, Linux-Desktop)       │  Aufnahme-Ansicht, Transkript+Sprung,
│                                                │  Suche, Zusammenfassung, Export/Löschen
├───────────────────────────────────────────────┤
│ Application (Use-Cases / Pipeline)             │  Aufnahme steuern, Transkriptions-Queue,
│                                                │  Summary anstoßen, Modell-Lifecycle
├───────────────────────────────────────────────┤
│ Domain (rein Dart)                             │  Entitäten, Interfaces, Policies
│                                                │  (Confidence-Schwellen, Anti-Halluzination)
├───────────────────────────────────────────────┤
│ Data (Repository-Impl.)                        │  DTO↔Domain, DAOs
├──────────────┬───────────────┬─────────────────┤
│ Plain SQLite │ AiEngine      │ Project/File-    │
│ (Drift+FTS5) │ (nativ,       │ Store           │
│              │  FFI/Subproz.)│ (Projekt=Ordner)│
├──────────────┴───────────────┴─────────────────┤
│ Native Engines: whisper.cpp · llama.cpp         │  CPU-only, sequenziell geladen
└─────────────────────────────────────────────────┘
```

### Begründung je Schicht (v1)
| Schicht | Verantwortung | Warum getrennt |
|---------|---------------|----------------|
| Presentation | Darstellung, Interaktion, State (Riverpod) | volatilste Schicht, keine Fachregeln |
| Application | Ablauf-Orchestrierung, Transaktions-/Queue-Grenzen, Modell-Lifecycle | ein Ort für Pipelines |
| Domain | Fachmodell + Regeln (Confidence, Markierung) | stabil, voll testbar, framework-frei |
| Data | Repository-Impl., Mapping | kapselt SQLite/Engines/Dateien |
| Native Engines | Transkription + Zusammenfassung | austauschbar hinter `AiEngine`-Interface |

## Prozess-Sicht: **sidecar-frei** (die zentrale v1-Vereinfachung)
v1 ist ein **einzelner Prozess**: die Flutter-App treibt die nativen Engines direkt an.
```
┌───────────────────────────────────────────────────────────┐
│ Flutter-App (ein Prozess, Linux-Desktop)                   │
│   UI · Application · Domain · Data · Drift/SQLite(FTS5)     │
│                        │                                   │
│                 AiEngine (Interface)                       │
│                        │  FFI / Subprozess                 │
│                        ▼                                   │
│      whisper.cpp (large-v3-turbo)   llama.cpp (7B GGUF)    │  CPU-only,
│      ── sequenziell geladen (nie gleichzeitig) ──          │  -ngl 0
└───────────────────────────────────────────────────────────┘
                    kein Python · kein Netz · keine Cloud
```

**Warum kein Sidecar in v1:** Spike C hat die Sidecar-Mechanik (Loopback-Bindung,
Token-Auth, Prozess-Orchestrierung) zwar bestätigt, doch Spike A/B haben gezeigt, dass die
nativen Engines den v1-Kernloop auf dem CPU-FLOOR bereits treu und schnell genug erledigen —
damit entfällt der Python-Sidecar (und das Python-Bundling) für v1; er kehrt erst in v2
zurück, wenn seine Rechtfertigung greift (GPU-faster-whisper, Diarization, OCR).

## Die `AiEngine`-Abstraktion (zukunftssicher, ohne v1 zu belasten)
Die Application-Schicht kennt nur ein Interface:
```
abstract interface class AiEngine {
  Stream<TranscriptSentence> transcribe(TranscribeRequest req);
  Future<Summary> summarize(SummarizeRequest req);
}
```
- **v1-Implementierung:** `NativeAiEngine` (whisper.cpp/llama.cpp via FFI bzw. Subprozess).
- **v2-Implementierung (später):** `SidecarAiEngine` (GPU/Python) — **slottet hinter
  demselben Interface ein**, ohne UI/Domain zu ändern. Das ist die einzige Vorleistung,
  die v1 für die spätere Asymmetrie erbringt.

## Modell-Lifecycle: **sequenzielles Laden** (v1-Pflicht aus Spike A/B)
Auf dem 16-GB-FLOOR dürfen Whisper (~2 GB) und der 7B-Summarizer (~7,9 GB) **nicht
gleichzeitig** resident sein. Der `ModelManager` erzwingt:
```
Whisper laden → alle Segmente transkribieren → Whisper ENTLADEN
             → LLM laden → zusammenfassen → LLM entladen
```
Das entspricht ohnehin dem natürlichen Ablauf („erst aufnehmen, dann transkribieren, dann
zusammenfassen") und ist damit keine künstliche Einschränkung, sondern die passende Form.

## Nebenläufigkeit & Entkopplung
- **Aufnahme** läuft in einem dedizierten, hochpriorisierten nativen Pfad, **entkoppelt**
  von der Transkription (asynchrone, persistente Queue). Ein Absturz der Transkription
  gefährdet nie die laufende Aufnahme (Details Kap. 13).
- Schwere Dart-Arbeit in **Isolates**; UI-Thread bleibt frei.
- Engine-Aufrufe sind CPU-lastig, aber async — die UI zeigt Fortschritt/Streaming an.

## State-Management & DI
- **State:** Riverpod (kompilezeit-sicher, testbar, gut für async Pipelines).
- **DI:** Riverpod-Provider; Engines/Repositories werden als **Interfaces** injiziert →
  Austauschbarkeit (Modelle, später Sidecar) und Mockbarkeit in Tests.
