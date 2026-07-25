# 16 — Roadmap (v1 → v1.1 → v2 → später)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

Wertorientiert und personal-first: zuerst der zuverlässige Kernloop für **dich** auf
**Linux-Desktop**, dann Datenschutz-Härtung, dann Lern-/Wissensfunktionen, zuletzt weitere
Plattformen/Cloud.

## v1 — „Verlässlich aufnehmen, transkribieren, verstehen" (Linux-Desktop)
Der Kernloop, sidecar-frei, CPU-tauglich (FLOOR):
- Aufnahme: Opus, 5-min-Segmente, VAD-Gating, Crash-Recovery
- Transkription: whisper.cpp `large-v3-turbo` (CPU), Zeitstempel + Confidence
- Qualität: unsichere Stellen `[Unklare Passage]`, Wiederholungs-/`no_speech`-Guardrails
- Transkript-Ansicht mit **Sprung zur Audiostelle**, Nutzerkorrektur
- **Volltextsuche** (FTS5)
- **Eine** transkriptbasierte Zusammenfassung (7B GGUF, treu)
- Persistenz: **Plain-SQLite** + Projekt-Ordner
- Export **MD/JSON**, **sicheres Löschen**
- **Sequenzielles Modell-Laden** (Whisper ↔ LLM nie koresident)

**Definition of Done:** Du nutzt EchoNote selbst regelmäßig für echte Vorlesungen und
ziehst es dem bisherigen Vorgehen vor.

## v1.1 — Datenschutz-Härtung (erstes Folge-Ticket)
- **SQLCipher** (AES-256) für die DB + **Schlüsselverwaltung** (libsecret), optional Passcode
- Krypto-Shredding beim Löschen
- *(orthogonal, bewusst nach dem grünen Kernloop)*

## v2 — „Lernen & interagieren" + Desktop-GPU
- Mehrstufige Zusammenfassung (Kurz/Mittel/Ausführlich/Prüfung)
- **RAG-Chat mit Quellen** (sqlite-vec + ONNX-Embeddings, Hybridsuche)
- Karteikarten (SRS) + Quiz
- Knowledge Extraction (Termine/Aufgaben/Definitionen) + Kalender-**Vorschläge**
- Diarization, Kapitelerkennung, erweiterte Quality-Marker
- OCR/Formeln, Export PDF/DOCX/HTML
- **Python-Sidecar + faster-whisper (GPU)** (Mechanik in Spike C validiert), Diarization/OCR
- Modell-Management-UI (Download/Wechsel)

## Später — Plattformen, Sync, Produkt
- **Mobile** (Android/iOS) via whisper.cpp/llama.cpp-FFI
- **Windows** + Packaging (PyInstaller für Sidecar)
- **Sync** (Nextcloud/WebDAV/Syncthing) + E2E
- Team/Cloud-Backend (self-hostable), Web-App, REST/CLI/MCP, Plugins
- Verkauf als Produkt

## Querschnitt (ab v1 mitlaufend)
- Tests (Unit/Integration/Golden), CI/CD (GitHub Actions)
- Anti-Halluzinations-Policies in `domain` (Confidence-Schwelle, VAD, Repetition-Guard)
- Lokales, redigiertes Logging + Crash-Recovery
- Vor v1-Fixierung: Transkriptqualität an 1–2 weiteren echten Vorlesungen gegenprüfen
