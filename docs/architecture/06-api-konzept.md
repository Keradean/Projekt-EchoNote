# 06 — Interne Schnittstellen (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

In v1 gibt es **keine Netzwerk-API und keinen Sidecar** — nur **interne Dart-Verträge**.
Die Application-Schicht spricht ausschließlich Interfaces an; konkrete Technik (native
Engines, SQLite, Dateien) liegt in den Implementierungen.

## Domain-Verträge (Dart)

```
// Aufnahme
abstract interface class RecordingController {
  Future<void> start(ProjectId p);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Stream<RecordingStatus> status();      // idle…done/recovering
}

// KI-Engine (v1: nativ; v2: Sidecar slottet hinter dasselbe Interface)
abstract interface class AiEngine {
  Stream<TranscriptSentence> transcribe(TranscribeRequest req);
  Future<Summary> summarize(SummarizeRequest req);
}

// Modell-Lifecycle (sequenzielles Laden, Spike A/B)
abstract interface class ModelManager {
  Future<void> load(ModelKind kind);     // whisper | llm
  Future<void> unload(ModelKind kind);
  ModelKind? get active;
}

// Persistenz / Suche / Export
abstract interface class ProjectRepository { … }
abstract interface class TranscriptRepository {
  Future<void> upsertSentences(List<TranscriptSentence> s);
  Stream<TranscriptSentence> watch(RecordingId r);
  Future<List<SearchHit>> search(String query);   // FTS5
}
abstract interface class Exporter {
  Future<File> exportMarkdown(ProjectId p);
  Future<File> exportJson(ProjectId p);
}
```

## v1-Implementierung: `NativeAiEngine`
- **Transkription:** treibt **whisper.cpp** (`large-v3-turbo`, CPU) an und liefert Sätze mit
  `start_ms/end_ms/confidence/audio_ref` **gestreamt**, sodass die UI früh anzeigt und der
  Store inkrementell schreibt.
- **Zusammenfassung:** treibt **llama.cpp** (7B-GGUF, CPU, strenger System-Prompt, `temp 0`)
  an und liefert eine `Summary`.
- **Anbindung:** bevorzugt **FFI** gegen die nativen Bibliotheken (whisper.cpp/llama.cpp);
  ein Subprozess-Aufruf der CLIs ist der einfachere Zwischenschritt. **Hinweis aus Spike C:**
  CLI-stdout-Scraping ist unsauber (Banner im Output) → für v1-Produktion **FFI/Library**
  statt CLI-Parsing anstreben.
- **Lifecycle:** nutzt `ModelManager`, um vor der Zusammenfassung Whisper zu entladen und
  das LLM zu laden (nie koresident).

## Request-/Response-Formen (Kurz)
```
TranscribeRequest { segmentPath, language='de', model, vad=true }
TranscriptSentence { text, startMs, endMs, confidence, audioRef, isUncertain }
SummarizeRequest  { recordingId, level='standard' }
Summary           { text, model, basedOnTranscriptHash }
SearchHit         { sentenceId, recordingId, snippet, audioRef, score }
```

## Fehler- und Statusmodell (einheitlich)
- Domain nutzt `Result<T, AppError>`; `AppError { code, userMessage, retryable, details }`.
- Stabile, maschinenlesbare Codes, z. B. `MODEL_NOT_LOADED`, `DECODE_FAILED`,
  `LOW_RESOURCES`, `RECORDING_RECOVERED`.
- `retryable` steuert Retry/Backoff der Application-Schicht (Kap. 13); technische `details`
  nur ins Log, nie in die UI.

## Was v1 bewusst NICHT hat
- **Keine lokale Loopback-HTTP-API / kein Token-Auth** — das ist Teil des **Sidecars (v2)**.
  Die Mechanik ist in Spike C validiert und wartet hinter der `AiEngine`-Abstraktion.
- **Keine externe REST-/CLI-/MCP-API** (später, Kap. 19).
- Keine RAG-/Chat-/Embedding-Endpunkte (v2).
