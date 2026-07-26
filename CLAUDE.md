# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Was dieses Repo ist

EchoNote — lokale, offline- und datenschutzorientierte KI-Wissensplattform
(Audio → Transkription → Suche → Zusammenfassung; später RAG-Chat/Karteikarten).
**Dokumentation und Commit-Sprache: Deutsch.**

Das Repo enthält dreierlei, klar getrennt:
- `docs/architecture/` — verbindliche Spezifikation (Scope, Entscheidungen, v1-Kapitel, Backlog)
- `spikes/` — **Wegwerf-Code** zur Annahme-Validierung; geht nie in die Codebasis über
- `apps/` + `packages/` — **Produktionscode** (Flutter-Monorepo, Dart pub *workspace*)

## Gate-basierter Workflow (nicht überspringen)

Arbeit läuft in Phasen mit **Freigabe-Gates durch den Nutzer**. Nie eine Phase oder ein
Modul starten, bevor das vorige freigegeben ist. Innerhalb eines Moduls: kleine Batches,
danach Zwischencheck. Nie committen ohne Aufforderung (der Nutzer committet selbst).

Phase 0 (Scope), Phase 1 (Spikes), Phase 2 (v1-Architektur) sind **abgeschlossen**;
Phase 3 (Code) läuft entlang `docs/architecture/v1-backlog.md` (M0…M7).

Lesepfad zum Verständnis:
`00-MVP-SCOPE.md` → `B-technologieentscheidungen.md` → `spikes/PHASE-1-SUMMARY.md`
→ v1-Kapitel → `v1-backlog.md`. Navigation + Kapitelstatus: `docs/architecture/00-INDEX.md`.

## Drei nicht verhandelbare Prinzipien

1. **Keine Halluzinationen** — KI-Ausgaben nur aus tatsächlichem Transkript; Unsicheres als
   `[Unklare Passage HH:MM:SS]` markieren, nie erfinden.
2. **Privacy-First** — Daten lokal; kein automatischer Upload.
3. **Offline-First** — alle v1-Funktionen ohne Internet.

Entscheidungsprioritäten: Datenschutz > Zuverlässigkeit > Datenqualität > Offline >
Wartbarkeit > Performance > Skalierbarkeit > Entwicklungsgeschwindigkeit > Kosten.
Schwachen Vorgaben begründet widersprechen.

## Häufige Befehle

⚠️ **Flutter liegt NICHT im PATH der Tool-Shell.** Jedem Befehl voranstellen:
```bash
export PATH="/home/dennis/development/flutter/bin:$PATH"
```

```bash
flutter pub get                                     # Workspace-weit (Repo-Root)
dart analyze                                        # muss "No issues found!" sein
cd packages/database && dart run build_runner build --delete-conflicting-outputs  # Drift-Codegen
```
Tests (pure-dart-Packages mit `dart test`, App mit `flutter test`):
```bash
cd packages/audio_engine && dart test                          # ganzes Package
cd packages/audio_engine && dart test test/kill_recovery_test.dart   # einzelne Datei
cd packages/transcription && dart test -n "Repetition"         # einzelner Test per Name
cd apps/desktop && flutter test
```
Test-Packages: `common`, `domain`, `database`, `audio_engine`, `transcription` (+ `apps/desktop`).

Lang laufende Abnahme-Harnesse (kein Teil von `dart test`):
```bash
# 2-h-Dauerlauf: Schreiblast/fsync/Rollover/RSS (Fake-Quelle + echter ffmpeg-Encoder)
cd packages/audio_engine && dart run test/endurance_harness.dart <AUSGABEDIR> 120 300
```

## Architektur — das große Bild

Schichtung (Abhängigkeiten zeigen **immer nach innen**):
`apps/desktop` (Flutter UI + Riverpod-DI) → Application/Use-Cases → `domain` → `database`/Engines.

- **`domain` und `common` sind framework-frei** (kein Flutter, kein I/O) — durch einen
  Import-Lint-Test in beiden Packages **erzwungen**. `domain` re-exportiert `common` voll.
- **Alles läuft über Interfaces aus `domain`** (`RecordingController`, `TranscriptionEngine`,
  `SummaryEngine`, `ModelManager`, Repositories, `Exporter`). Engines sind austauschbar;
  der spätere v2-Sidecar slottet hinter dieselben Verträge.
- **Fehler:** `Result<T>`/`Ok`/`Err` mit `AppError{code,userMessage,retryable,details}` —
  keine Exceptions für erwartbare Fehler; `details` nur ins Log, nie in die UI.
- **v1 ist sidecar-frei und CPU-only:** die App treibt whisper.cpp/llama.cpp direkt
  (Subprozess/FFI). Kein Python, kein Netz im Betrieb.

### Vier Invarianten, gegen die man nicht bauen darf
1. **Sequenzielles Modell-Laden.** 7B-LLM (~7,9 GB) + Whisper (~2 GB) passen auf dem
   16-GB-FLOOR nicht koresident. Ablauf: Whisper laden → transkribieren → **entladen** →
   LLM laden → zusammenfassen. Nachweis gehört **gemessen** (VmHWM), nicht behauptet.
2. **Aufnahme ist lückenlos — kein VAD beim Aufnehmen.** Würde Stille schon beim Schreiben
   verworfen, verschöbe sich die Zeitachse und `audio_ref`, Sprung-zur-Quelle sowie das
   M6-Source-Grounding würden falsch. VAD sitzt **unmittelbar vor dem Whisper-Aufruf**.
3. **Crash-sicheres Schreibmodell** (`packages/audio_engine`): das offene Segment liegt als
   **rohes PCM** unter `<audioDir>/.scratch/seg_NNNN.pcm` und wird im Sekundentakt `fsync`t;
   fertige Segmente sind unveränderliche `part_NNNN.opus`. Rohes PCM hat **keinen
   Container-Zustand** — ein abgeschnittenes Ende bleibt gültiges Audio, ein abgebrochenes
   Ogg/Opus wäre beschädigt. Recovery beim Start finalisiert liegengebliebene Scratches.
4. **Nachvollziehbarkeit:** jeder Satz trägt `audio_ref` (Segment + segment-relativer
   Offset) und `confidence`; Satzzeiten liegen auf der **Gesamtzeitachse**.

### Modulstatus (Details: `docs/architecture/v1-backlog.md`)
M0 Skelett/DI/CI ✅ · M1 Persistenz (Drift/Plain-SQLite + FTS5) ✅ · M2 Audio-Engine ✅
(Kill-Test bestanden; 2-h-Dauerlauf war die letzte offene DoD-Zeile) · M3 Transkription
+ ModelManager (in Arbeit) · M4 Transkript-UI/Audio-Sprung · M5 Suche · M6 Zusammenfassung
· M7 Export/Löschen/Härtung.

**v1 bewusst NICHT:** Verschlüsselung (SQLCipher = erstes v1.1-Ticket), RAG/Chat,
Karteikarten, Diarization, OCR, Sync, Mobile, Windows.

## Zwei Hardware-Profile (jede Entscheidung gegen den FLOOR prüfen)

- **CEILING** (Dev-Maschine): RTX 4080 16 GB VRAM, 16C/32T, 31 GiB RAM — Obergrenze, **nicht** Zielwert.
- **FLOOR** (maßgeblich): **16 GB RAM, CPU-only, keine dGPU**. iGPU/Vulkan = Bonus.
- **Pass-Kriterium:** korrektes/treues Ergebnis **offline auf dem FLOOR**. Langsam/asynchron
  ist erlaubt — **Echtzeit ist nicht gefordert**. Bei Messungen Threads ~8 und GPU-Offload
  aus (`-ngl 0` / CPU-only-Build), sonst misst man versehentlich 4080-Tempo.

Validierte Untergrenzen (aus den Spikes, siehe `spikes/PHASE-1-SUMMARY.md`):
**Summary-LLM = 7B-Klasse** (3B halluziniert → ungeeignet) · **Transkription =
`large-v3-turbo`** (`small` verstümmelt Fachbegriffe + erzeugt Wiederholungsschleifen).

## Große Artefakte liegen AUSSERHALB des Repos

Modelle, gebaute Runtimes und Testaudio (~9,5 GB) in `~/echonote-spike-cache/`:
`models/` (*.gguf + ggml-*.bin) · `llama.cpp/` und `whisper.cpp/` (CPU-only Builds mit
`build/bin/{llama,whisper}-cli`) · `tools/` (portables cmake — **System-cmake fehlt**) ·
`audio/`. **Vor Downloads über wenige MB beim Nutzer nachfragen** (Größe + Quelle nennen).

Runtimes FLOOR-treu neu bauen (CPU-only, ohne AVX-512-Beschleunigung):
```bash
CMAKE=~/echonote-spike-cache/tools/cmake-*/bin/cmake
"$CMAKE" -B build -DGGML_CUDA=OFF -DGGML_NATIVE=OFF -DLLAMA_CURL=OFF \
  -DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release
"$CMAKE" --build build --config Release -j 8 --target llama-cli   # bzw. whisper-cli
```

## Umgebungs-Fallen (haben real Zeit gekostet)

- **Die Bash-Tool-Shell ist zsh**, nicht bash: unquoted `$var` macht **kein**
  Word-Splitting — `for x in $list` bricht. Werte explizit iterieren/quoten.
- **Drift:** ein Spalten-Getter darf nicht `text`/`integer`/`boolean` heißen (kollidiert mit
  dem Column-Builder → rekursiver Getter, Tabelle wird nicht generiert). Deshalb heißt die
  Textspalte in `Sentences`/`Summaries` `content` (Mapping auf `.text` im Repository).
- **`Stream.listen` wartet async-Callbacks nicht ab.** Im Audio-Pfad führte das zu einem
  Crash mitten im Segment-Rollover. Schreibende Operationen serialisieren (Future-Chain-Lock)
  und Backpressure via `subscription.pause(future)` — Regressionstest existiert.
- Python ist **3.14 ohne `pip`** — für v1 irrelevant (sidecar-frei), aber kein Weg für
  faster-whisper/CTranslate2.

## Konventionen

- **Doku auf Deutsch**, sauber nach Anytype importierbar (keine überflüssigen Code-Zäune am
  Dateiende; Mermaid ok).
- Kapitelstatus siehe `00-INDEX.md`: **v1-fokussiert** sind 01–06, 08, 09, 11–13, 15, 16
  (+ `v1-backlog.md`). **Noch Alt-Entwurf** (Vollausbau, nicht v1-maßgeblich): 07, 10, 14,
  17–20 — nicht löschen bis ersetzt; 14/17/18 just-in-time beim jeweiligen Modul nachziehen.
- Weicht Code begründet von der Spec ab, **Spec sofort nachziehen** (z. B. VAD-Position),
  damit Doku und Code nie widersprechen.
- Architekturentscheidungen nach dem 6-Schritte-Schema: Problem → Anforderungen → Optionen
  (Tabelle) → Vor/Nachteile → Empfehlung → Begründung.
