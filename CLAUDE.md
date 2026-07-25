# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Was dieses Repo ist (und was nicht)

EchoNote ist eine geplante lokale, offline- und datenschutzorientierte KI-Wissensplattform
(Audio → Transkription → Suche → Zusammenfassung → später RAG-Chat/Karteikarten).

**Aktueller Zustand: reines Architektur-/Planungs-Repo. Es gibt noch KEINEN
Produktionscode** — nur Spezifikationsdokumente (`docs/`) und Wegwerf-Spikes (`spikes/`).
Kein Git-Repo. Dokumentation ist auf **Deutsch**.

Der einzige ausführbare Code liegt in `spikes/` und ist **ausdrücklich Wegwerf-Code** zur
Validierung von Annahmen — nichts davon geht in die spätere Codebasis über.

## Gate-basierter Workflow (nicht überspringen)

Die Arbeit läuft in Phasen mit **Freigabe-Gates durch den Nutzer**. Nie eine Phase
starten, bevor die vorige freigegeben ist. Nie Produktionscode schreiben, solange
Architektur/Datenmodell/Schnittstellen nicht definiert und freigegeben sind.

- **Phase 0 — MVP-Scope** → `docs/architecture/00-MVP-SCOPE.md` (**freigegeben**).
- **Phase 1 — Risiko-Spikes** → `spikes/REPORT-A/B/C-*.md`, `spikes/PHASE-1-SUMMARY.md`
  (**abgeschlossen**: 7B/turbo tragfähig, sidecar-frei).
- **Phase 2 — v1-Architektur** → v1-fokussierte Kapitel + `docs/architecture/v1-backlog.md`
  (**geschrieben**; Backlog wartet auf Freigabe).
- **Phase 3 — Code** erst nach Backlog-Freigabe. Empfohlene Baureihenfolge: **M0 → M1 → M2**
  (M2 Audio-Engine zuerst, da crash-sichere Aufnahme das einzige nicht gespikte Kernrisiko ist).

Der Einstiegspunkt zum Verständnis ist immer diese Kette:
`00-MVP-SCOPE.md` → `B-technologieentscheidungen.md` → `PHASE-1-SUMMARY.md` → v1-Kapitel →
`v1-backlog.md`. `docs/architecture/00-INDEX.md` ist die Navigations-Übersicht (mit
Kapitel-Statustabelle: welche v1-fokussiert, welche noch Alt-Entwurf).

## Drei nicht verhandelbare Prinzipien

1. **Keine Halluzinationen** — KI-Ausgaben nur aus tatsächlichem Transkript; Unsicheres
   als `[Unklare Passage HH:MM:SS]` markieren, nie erfinden.
2. **Privacy-First** — Daten lokal; kein automatischer Upload; Cloud/Sync optional + E2E.
3. **Offline-First** — alle Kernfunktionen ohne Internet.

Bei Technologieentscheidungen gilt die Prioritätsreihenfolge (aus B): Datenschutz >
Zuverlässigkeit > Datenqualität > Offline > Wartbarkeit > Performance > Skalierbarkeit >
Entwicklungsgeschwindigkeit > Kosten. Widersprich schwachen Vorgaben begründet.

## Bestätigter Tech-Stack (Schritt B) + v1-Ergebnisse (Spikes)

Kernentscheidungen: **Flutter** (eine Codebasis, `dart:ffi`) · **Opus** 16 kHz/24–32 kbps,
5-min-Segmente · Transkription **faster-whisper (GPU)** + **whisper.cpp (CPU/Mobile)** ·
LLM **llama.cpp/GGUF** + ONNX-Hilfsmodelle · **Drift/SQLite + FTS5 + sqlite-vec** ·
RAG **ONNX-Embeddings + sqlite-vec** (Hybridsuche).

Durch Phase-1-Spikes **validiert/präzisiert für v1** (siehe `PHASE-1-SUMMARY.md`):
- **Summary-LLM-Untergrenze = 7B-Klasse** (Qwen2.5-7B-Q4). 3B halluziniert → ungeeignet.
- **Transkriptions-Default = whisper `large-v3-turbo`**; `small` verstümmelt Fachbegriffe
  + Wiederholungsschleifen → nur Notfall-Fallback.
- **Sequenzielles Modell-Laden ist v1-Pflicht** (16 GB RAM): 7B-LLM (~7,9 GB) + Whisper
  (~2 GB) nicht koresident. Ablauf: Whisper laden → transkribieren → entladen → LLM laden.
- **Python-Sidecar NICHT auf v1-Kritikpfad**: native whisper.cpp+llama.cpp via
  FFI/Subprozess tragen v1 auf Linux-Desktop → v1 **ohne Python-Bundling**. Sidecar ist
  v2/CEILING (GPU-faster-whisper, Diarization, OCR).
- **SQLCipher/Verschlüsselung**: aus v1 herausgelöst → **erstes v1.1-Ticket**; v1 nutzt
  Plain-SQLite.

## Zwei Hardware-Profile (jede v1-Entscheidung gegen den FLOOR prüfen)

- **CEILING** (Dev-Maschine): RTX 4080 16 GB VRAM (CUDA), 16C/32T, 31 GiB RAM.
- **FLOOR** (Zielboden, maßgeblich): **16 GB RAM, CPU-only, keine dGPU**. iGPU/Vulkan =
  Bonus, keine Anforderung.
- **Spike-Pass-Kriterium:** korrektes/treues Ergebnis **offline auf dem FLOOR**.
  Langsam/asynchron ist erlaubt — **Echtzeit ist nicht gefordert**. Bei CPU-Messungen
  Threads auf ~8 begrenzen und GPU-Offload aus (`-ngl 0` / CPU-only-Build), sonst wird
  versehentlich 4080-Tempo gemessen.

## Große Artefakte liegen AUSSERHALB des Repos

Modelle, gebaute Runtimes und Testaudio (~9,5 GB) liegen bewusst nicht im Repo, sondern in
`~/echonote-spike-cache/`:
```
~/echonote-spike-cache/
├── models/       *.gguf (LLM) + ggml-*.bin (Whisper)
├── llama.cpp/    CPU-only Build → build/bin/llama-cli
├── whisper.cpp/  CPU-only Build → build/bin/whisper-cli
├── tools/        portables cmake (kein System-cmake vorhanden)
└── audio/        Testaufnahmen / 16k-mono-Konvertate
```
Umgebung: Python **3.14**, **kein `pip`**, System-`cmake` **fehlt** (portables cmake in
`tools/` nutzen). `ffmpeg` vorhanden. Vor mehrere-GB-Downloads immer beim Nutzer
nachfragen (Größe + Quelle nennen).

## Häufige Befehle

Spikes reproduzieren (Wegwerf-Harness, messen Tempo + Peak-RAM via `/proc/PID/VmHWM`):
```bash
# Spike A — Halluzinationstest (LLM), CPU-only
MODEL=~/echonote-spike-cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf THREADS=8 \
  spikes/spike-a-hallucination/run.sh          # Ausgabe gegen answer_key.md / eval.md prüfen

# Spike B — Transkription (whisper.cpp), CPU-only; AUDIO = beliebiges Format
AUDIO=~/echonote-spike-cache/audio/<datei> \
  MODEL=~/echonote-spike-cache/models/ggml-large-v3-turbo.bin THREADS=8 \
  spikes/spike-b-transcription/run.sh

# Spike C — minimaler Sidecar (loopback + Token + Orchestrierung), nur stdlib
spikes/spike-c-sidecar/run_c.sh
```

Runtimes bei Bedarf neu bauen (CPU-only, ohne AVX-512-Beschleunigung, damit FLOOR-treu):
```bash
CMAKE=~/echonote-spike-cache/tools/cmake-*/bin/cmake
"$CMAKE" -B build -DGGML_CUDA=OFF -DGGML_NATIVE=OFF -DLLAMA_CURL=OFF \
  -DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release   # im jeweiligen llama.cpp/whisper.cpp
"$CMAKE" --build build --config Release -j 8 --target llama-cli   # bzw. whisper-cli
```

Architektur-Gesamtdokument aus Einzelkapiteln neu zusammenführen:
```bash
# erzeugt docs/EchoNote-Architektur-Gesamt.md (v1-only) aus B + den v1-Kapiteln:
# 01,02,03,04,05,06,08,09,11,12,13,15,16  (07/10/14/17–20 = Alt-Entwürfe, ausgelassen)
```

## Wichtige Konventionen

- **Doku auf Deutsch**, sauber nach Anytype importierbar (keine überflüssigen Code-Zäune
  am Dateiende; Mermaid-Blöcke ok).
- Kapitel-Status siehe `00-INDEX.md`: **v1-fokussiert (Phase 2)** sind 01–06, 08, 09,
  11–13, 15, 16 (+ `v1-backlog.md`). **Noch Alt-Entwurf** (Vollausbau, nicht v1-maßgeblich):
  07, 10, 14, 17–20 — nicht löschen bis ersetzt; 14/17/18 just-in-time beim jeweiligen Modul
  nachziehen. Maßgeblich bleiben `00-MVP-SCOPE.md`, `B-technologieentscheidungen.md`,
  `PHASE-1-SUMMARY.md`, die v1-Kapitel und `v1-backlog.md`.
- Bei jeder wichtigen Architekturentscheidung dem 6-Schritte-Schema folgen: Problem →
  Anforderungen → Optionen (Tabelle) → Vor/Nachteile → Empfehlung → Begründung.
