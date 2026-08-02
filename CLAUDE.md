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
`00-MVP-SCOPE.md` → `B-technologieentscheidungen.md` (inkl. Entscheidung 9: deutsche
Tokenisierung) → `spikes/PHASE-1-SUMMARY.md` → v1-Kapitel → `v1-backlog.md`
(trägt je Modul die **gemessenen** Abnahme-Ergebnisse) → `M6-grounding-konzept.md`.
Navigation + Kapitelstatus: `docs/architecture/00-INDEX.md`.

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
Test-Packages: `common`, `domain`, `database`, `audio_engine`, `transcription`,
`model_manager`, `ai_engine`, `export` (+ `apps/desktop`).

Integrationstests laufen gegen die **echte Linux-App** und brauchen ein Gerät:
```bash
cd apps/desktop && flutter test integration_test/transcript_jump_test.dart -d linux
cd apps/desktop && flutter test integration_test/search_jump_test.dart -d linux
# M6(d): Audio → whisper.cpp → 7B → Klick auf den Beleg → Ton (~5 min, echte Modelle)
cd apps/desktop && flutter test integration_test/summary_jump_test.dart -d linux
# M7: exportieren + löschen per Klick an der echten App (schnell, ohne Modelle)
cd apps/desktop && flutter test integration_test/export_erase_test.dart -d linux
# M8: aufnehmen per Knopfdruck — inkl. Lauf am ECHTEN Mikrofon (PulseAudio)
cd apps/desktop && flutter test integration_test/recording_test.dart -d linux
# M9: starten, während des Laufs die Seite wechseln, zurückkommen (echtes whisper.cpp, ~20 s)
cd apps/desktop && flutter test integration_test/transcription_run_test.dart -d linux
# M11a: umbenennen, App neu aufbauen, Name ist noch da (schnell, ohne Modelle)
cd apps/desktop && flutter test integration_test/rename_recording_test.dart -d linux
# M11b: eine von zwei Aufnahmen löschen — DB, beide Indizes, Datei und Ordner
cd apps/desktop && flutter test integration_test/delete_recording_test.dart -d linux
# M11c: per Ziehen in ein anderes Projekt — Zuordnung wandert, keine Datei bewegt sich
cd apps/desktop && flutter test integration_test/move_recording_test.dart -d linux
```
GPU-Wege (brauchen den CUDA-Build in `~/echonote-spike-cache/whisper.cpp/build-cuda/`):
```bash
cd apps/desktop && flutter test test/runtime_profile_test.dart   # welche Wahl faellt hier?
cd apps/desktop && flutter test test/gpu_transcription_test.dart # GPU vs. erzwungene CPU
```
CUDA-Build herstellen (CPU-Build bleibt unberührt):
```bash
cd ~/echonote-spike-cache/whisper.cpp && PATH=/opt/cuda/bin:$PATH \
  ~/echonote-spike-cache/tools/cmake-*/bin/cmake -B build-cuda -DGGML_CUDA=ON \
  -DGGML_NATIVE=OFF -DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release \
  -DWHISPER_BUILD_TESTS=OFF -DCMAKE_CUDA_ARCHITECTURES=89
```

⚠️ **„Real-Path" im Test ≠ das Programm, das der Nutzer startet.** `flutter test … -d linux`
baut sich ein **eigenes Debug-Bundle** und fasst den Release-Build **nie** an. Der Starter
(`~/.local/bin/echonote`, lokale Einrichtung) startet dagegen
`build/linux/x64/release/bundle` — und **baut nichts**. Beides driftet auseinander, sobald
jemand nach einem Modul nicht neu baut.

Real passiert (31.07.2026): Ein „Drag & Drop geht nicht" wurde als Fehler gemeldet und
gesucht, obwohl der Code in Ordnung war — gestartet wurde ein Release-Build von vor M9, in
dem M9, M10 und das ganze Kontextmenü der Aufnahme (M11) schlicht nicht enthalten waren.
Nach jedem Modul deshalb:
```bash
cd apps/desktop && flutter build linux --release
```
Das Startskript **warnt** inzwischen, wenn eine Quelldatei neuer ist als
`bundle/lib/libapp.so`, und lässt den Start bestätigen — die Warnung landet auch im Log
(`~/EchoNote/echonote.log`). Verlassen sollte man sich nicht allein darauf: Sie prüft
Zeitstempel, keine Inhalte.

⚠️ **Binärdateien nicht per String-Grep auf Features prüfen.** Dart legt Strings mit
typografischen Zeichen (`…`, `—`, `„`) als **UTF-16** ab; sie sind per Byte-Suche im
AOT-Snapshot unauffindbar. Bei derselben Fehlersuche führte das zu einer falschen
Zwischendiagnose („5.2/5.3 fehlen im Build"). Belastbar sind nur **reine ASCII-Marker** —
am besten die Widget-Keys (`drop-project-`, `delete-recording-confirm-yes`).

⚠️ **Zieh-Gesten im Test in vielen kleinen Schritten**, nicht als ein `moveTo`. Ein
Einzelsprung legt die Strecke in **einem** Zeigerereignis zurück und landet in der
Gestenarena anders als eine echte Maus; ein Zug, den ein Scroll-Erkenner schlucken würde,
geht so trotzdem durch. Muster: `ziehSchrittweise` in `test/move_recording_test.dart`
(20 Schritte, `PointerDeviceKind.mouse`), dazu die Prüfung, dass das Feedback-Widget
wirklich am Zeiger hängt.

⚠️ **`pumpAndSettle` ist während eines Transkriptionslaufs unbrauchbar** — der
Lauf-Indikator tickt im Sekundentakt, die Oberfläche kommt nie zur Ruhe. In Widget-Tests
kommt hinzu, dass der Lauf zwischen der **künstlichen** Zeit des Tests und **echter**
SQLite-Arbeit wechselt: `pump` treibt nur die eine Seite, `runAsync` nur die andere.
Beide abwechselnd (siehe `settle()` in `test/transcription_run_test.dart`).

Golden-Datei des Exports bewusst neu schreiben (sie ist die von Hand gelesene Fassung):
```bash
cd packages/export && UPDATE_GOLDEN=1 dart test test/render_test.dart
```

Harnesse mit echten Modellen/Langläufen (bewusst **nicht** `*_test.dart`, damit sie nicht
in `dart test` landen):
```bash
# 2-h-Dauerlauf: Schreiblast/fsync/Rollover/RSS (Fake-Quelle + echter ffmpeg-Encoder)
cd packages/audio_engine && dart run test/endurance_harness.dart <AUSGABEDIR> 120 300
# Grounding-Tor gegen ECHTE 7B-Ausgabe + adversariale Injektion + Fakten-Sweep
cd packages/domain && dart run test/real_grounding_harness.dart <SAETZE.txt> <CLAIMS.json>
```

Die App gegen eine bestehende Datenbank starten (prüft echte Migrationen):
```bash
cd apps/desktop && flutter build linux --debug
ECHONOTE_STORAGE_DIR=<DIR> ./build/linux/x64/debug/bundle/echonote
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

### Sieben Invarianten, gegen die man nicht bauen darf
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
   **Je Aufnahme ein eigener Ordner** (`audioDirFor(recordingId)`, seit M8): Die
   Segmentnummerierung beginnt je Aufnahme bei 1 — in einem gemeinsamen Ordner
   überschriebe die zweite Aufnahme `part_0001.opus` der ersten. Deshalb muss die
   Wiederherstellung beim Start **alle** Aufnahmeordner scannen
   (`recoverPendingRecordingsProvider`) und jeden unter **seiner eigenen** ID retten;
   sonst bleibt genau der Absturzfall liegen, für den das Scratch-Modell gebaut wurde.
4. **Zwei Zeitachsen, nie verwechseln.** `sentence.startMs` ist **global** (Anzeige),
   `audio_ref.offsetMs` ist **segment-relativ** (Wiedergabe). Wer die Gesamtzeit an den
   Player gibt, springt bei Segment 3 um Minuten daneben — nichts stürzt ab, es stimmt nur
   nicht. Umrechnung ausschließlich über `AudioLocator` (`domain`); **keine zweite
   Sprung-Logik bauen**, auch nicht für die Suche.
5. **Ein Schreibpfad für beide Suchindizes.** `sentences_fts` (Wortsuche) und
   `sentences_trigram` (Substring/Komposita) werden **nur** in `_mirrorToIndexes` /
   `_removeFromIndexes` gepflegt, in derselben Transaktion wie der Satz. Getrennte Pflege
   ließe nach einem Absturz einen Index aktuell und den anderen veraltet zurück.
6. **Grounding: verwerfen statt markieren.** Jede Summary-Aussage muss durch
   `GroundingGate` (in `domain`); Unbelegtes wird **entfernt**, gezählt und bleibt
   einsehbar. Ab >30 % Verwerfungsquote gilt die ganze Zusammenfassung als abgelehnt.
   Der **Reduce-Schritt beim Chunking läuft durch dasselbe Tor** — er erzeugt neue
   Modellausgabe und wäre sonst die Hintertür. Persistiert (Schema v5) gilt dasselbe
   weiter: Verschwindet ein zitierter Satz, **fällt die Aussage mit ihm** (DB-Trigger
   `summary_claims_ad_source`) — geprüft wurde gegen genau diese Satzmenge, nicht gegen
   einen Rest davon. Und der **Export trägt die Vorbehalte mit**: Belege, Unsicherheits-
   marken, verworfene Aussagen, Fehlstellen, Disclosure. Das Dokument wird ohne die App
   gelesen.

7. **Lang laufende Vorgänge gehören nicht in den Seiten-State.** Transkription und
   Zusammenfassung dauern Minuten; eine Seite lebt Sekunden. Hängt der Vorgang an ihr, ist
   **jeder** Seitenwechsel eine Bruchstelle — die Fortsetzung nach `await` läuft gegen ein
   entsorgtes Widget, wirft, und weder Ergebnis noch Meldung erreichen den Nutzer (real
   passiert: `docs/BEFUND-transkript-anzeige.md`). Der Zustand gehört in einen Provider auf
   App-Ebene (`transcriptionRunProvider`), der **selbst** wartet und **selbst** auffrischt —
   und zwar für **alle** betroffenen Aufnahmen, denn `queue.drain()` arbeitet global. Das
   Widget zeigt nur an. Abfangen statt verlagern kuriert nur den einen Fall.
   Dasselbe gilt für **angekündigte** Vorgänge: Die Frist bis zum automatischen Start
   (M10) liegt aus demselben Grund im Controller und nicht in der Aufnahmeseite.
   Und: `queue.drain()` liest die offenen Segmente **einmal**; der Lauf arbeitet deshalb
   in **Durchgängen**, sonst bliebe alles liegen, was währenddessen fertig wird.

### Modulstatus (Details: `docs/architecture/v1-backlog.md`)
M0 Skelett/DI/CI ✅ · M1 Persistenz (Drift/Plain-SQLite + FTS5) ✅ · M2 Audio-Engine ✅
(Kill-Test + 2-h-Dauerlauf bestanden) · M3 Transkription + ModelManager ✅ (VAD-Wirkung,
Queue-Wiederaufnahme, gemessene Modell-Sequenz) · M4 Transkript-UI/Audio-Sprung ✅ ·
M5 Suche ✅ (deutsche Tokenisierung) · **M5.5 Referenz-Integrität ✅** (Schema v4:
Fremdschlüssel + CASCADE + Index-Trigger) · **M6 Zusammenfassung ✅** (a Grounding-Tor,
b GBNF + map-reduce, c Real-Lauf: MAP 25,8 % / REDUCE 12,5 % Verwerfungsquote,
d UI mit Fehlstellen-Banner und Sprung zum Beleg) · **M7 Export/Löschen ✅**
(Schema v5: Zusammenfassung samt Belegen persistiert; MD/JSON mit Belegen, Marken und
Disclosure; Lösch-Bestätigung mit Zahlen; `SummaryEngine`-Vertrag nachgezogen) ·
**M8 Aufnahme-UI ✅** (Startknopf für die M2-Engine, Ordner je Aufnahme,
Wiederherstellung über alle Aufnahmeordner, Real-Lauf am echten Mikrofon) ·
**M9 Lauf-Indikator + Diagnose-Panel ✅** (aus dem echten Gebrauch, siehe
`docs/BEFUND-transkript-anzeige.md`) · **M10 Auto-Transkription nach der Aufnahme ✅**
(Frist mit „Später", Durchgänge statt eines Durchlaufs — mehrere Aufnahmen reihen sich
in **einen** Lauf ein) · **M11 Aufnahmen verwalten**: (a) Umbenennen ✅,
(b) Löschen ✅, (c) Verschieben ✅ ·
**M12 GPU-Transkription ✅** (CUDA-Binary wird gewählt, wenn es **startet** —
gemessen RTF 0,0162 statt 0,335).

**Der Beschleuniger ist ein Wert, kein Sonderfall.** `RuntimeProfile` (`domain`) sagt,
welches Whisper-Binary und welcher `Accelerator` gilt; `WhisperRuntimeProbe`
(`transcription`) wählt. Die entscheidende Frage ist **nicht** „gibt es eine GPU?",
sondern **„startet dieses Binary hier?"** — ein CUDA-Binary ist gegen `libcudart`
gelinkt und startet ohne CUDA-Laufzeit **gar nicht** (Linker-Fehler vor der ersten
Codezeile). Falsch gewählt heißt: Die App transkribiert auf dem FLOOR überhaupt nicht.
`cpuOnly` erzeugt **immer** `-ng`, sonst nähme ein CUDA-Binary die GPU von selbst und
FLOOR-Messungen liefen still auf der GPU (`ECHONOTE_FORCE_CPU=1`).

**Anzeigename ≠ Speicherort.** `recording.title` ist Beschriftung, `recording.id` ist der
Ordner (`audioDirFor`). Umbenennen fasst **keine Datei** an; Segmentpfade und `audio_ref`
bleiben unberührt. Wer beides koppelt, macht jeden Tippfehler zum Datenverlust.
Feldweise Änderungen laufen über `Recording.copyWith` — `upsert` schreibt die **ganze**
Zeile, ein vergessenes Feld wäre gelöscht, nicht unverändert.

**Projektzugehörigkeit ist EIN Feld.** `project_id` steht ausschließlich auf `recordings`;
Segmente, Sätze, Zusammenfassung und Belegkette hängen an der Aufnahme-ID, der Audio-Ordner
ebenfalls (`audioDirFor`). Die FTS-Indizes kennen kein Projekt — die Suche ist **global**.
Verschieben ist deshalb ein Feld-Update ohne Dateibewegung. Wer daran etwas ändert (z. B.
Projekt in den Pfad aufnimmt), macht aus jedem Verschieben eine Pfadmigration — und aus
jedem übersehenen Pfad einen Beleg, der ins Leere zeigt.

**Löschen wird geerbt, nicht nachgebaut.** `RecordingRepository.delete` ist ein nacktes
`DELETE`; Kaskade und FTS-Trigger aus M5.5 tragen den Rest. Die Fremdschlüssel sind dabei
nicht nur Integrität, sondern **Schutz vor Wiederauferstehung**: Ein laufender
Transkriptionslauf schreibt Segmentzustände per `insertOnConflictUpdate` zurück und legte
eine gerade gelöschte Zeile ohne `PRAGMA foreign_keys = ON` wieder an — als Waise.

**v1 ist damit feature-komplett.** Was aussteht, ist **Abnahme, keine Programmierung**:
ein echter Mic-Lauf über 20–30 min (Backlog-Restrisiko) und die Eigennutzung als
Produkt-Abnahme. Diagnose-Panel (Kap. 14) nur, falls es beim Nutzen vermisst wird.

**Offene Restrisiken** (vor v1-Abschluss): ein echter Mikrofon-Lauf über ~20–30 min —
real gemessen sind bisher nur Sekunden (M8: 8 s, 3 Segmente); der 2-h-Dauerlauf nutzt
eine synthetische Quelle. Alles andere ist Nutzung, nicht Code.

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

Gemessene Speicherlage (VmHWM, CPU-only): Whisper `large-v3-turbo` **1804 MB**,
Qwen2.5-7B-Q4 **7547 MB** → sequenziell 7,5 GB + ~3 GB OS/App = **10,6 GB** von 16 GB;
koresident wären es 12,4 GB. Deshalb Invariante 1.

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
- **Drift-Datenklassen heißen wie die Domain-Entitäten** (`Summary`, `Project`, `Segment`).
  Wer `echonote_database` und `echonote_domain` zusammen importiert, bekommt
  `ambiguous_import`. Lösung: aus dem DB-Package **nur die Repositories/Helfer** per `show`
  holen (so in `apps/desktop/lib/di.dart` und in den DB-Tests).
- **Drift erzeugt aus `references()` KEINE Fremdschlüssel** — das dient nur der typsicheren
  Join-API. Für echte Constraints ist `customConstraint('NOT NULL REFERENCES … ON DELETE
  CASCADE')` nötig (ersetzt *alle* Spalten-Constraints, `NOT NULL` also mit angeben).
  Zusätzlich prüft SQLite Fremdschlüssel nur mit `PRAGMA foreign_keys = ON` pro Verbindung
  (steht in `beforeOpen`, läuft also **nach** der Migration — genau richtig für Rebuilds).
- **`ON DELETE CASCADE` erreicht FTS5-Virtualtabellen nicht.** Ohne den
  `AFTER DELETE`-Trigger auf `sentences` blieben gelöschte Inhalte durchsuchbar.
- **Waisen top-down aufräumen**, nicht kindzuerst: Verwaisung pflanzt sich von der Wurzel
  abwärts fort. Räumt man erst die Sätze, gelten sie noch als gültig — ihre Aufnahme
  existiert ja noch. `purgeOrphans` (public, damit Tests die *echte* Logik prüfen).
- **whisper.cpp liest kein Opus** (miniaudio, ffmpeg nicht einkompiliert). `WhisperCliRunner`
  dekodiert Segmente vorher nach 16 kHz mono WAV. Alle Unit-Tests waren grün, die Pipeline
  wäre trotzdem gebrochen — gefunden erst durch den zusammengesetzten Real-Pfad.
- **llama.cpp: `-j`/`-jf` (JSON-Schema) ist in dieser Revision defekt** („Failed to
  initialize samplers" bei *jedem* Schema). `--grammar-file` (GBNF) funktioniert — deshalb
  wird die Grammatik direkt geschrieben, nicht aus JSON-Schema erzeugt.
- **`grep` behandelt LLM-Ausgabe als Binärdatei**, weil der Prompt-Echo abgeschnittene
  Mehrbyte-Zeichen enthält → `grep -a` verwenden, sonst kommt scheinbar nichts zurück.
- Python ist **3.14 ohne `pip`** — für v1 irrelevant (sidecar-frei), aber kein Weg für
  faster-whisper/CTranslate2.

## Testhaltung

- **Mutationsprobe ist Pflicht bei Sicherheitszusagen.** Ein Test, der nicht fehlschlagen
  kann, zählt nicht. Etabliertes Vorgehen: Schutzmechanismus versuchsweise entfernen,
  prüfen, dass genau die zugehörigen Tests rot werden, dann zurücksetzen.
- **Real-Pfad schlägt Fixtures.** Die teuren Bugs (Opus↔whisper, Nebenläufigkeit im
  Rollover, Reihenfolge beim Waisen-Aufräumen) fanden sich ausschließlich am echten
  Zusammenspiel, nie an grünen Unit-Tests.
- **Fakes nach Bedeutung dispatchen, nicht nach Aufrufposition.** Ein positionsbasierter
  Fake verschluckt stillschweigend Ausgaben, sobald sich z. B. die Chunk-Zahl ändert — der
  Test prüft dann etwas anderes als gedacht (`_ScriptedRunner` unterscheidet am Prompt).
- Schema-Version nicht als Literal festnageln, wo sie nicht das Testziel ist — sonst bricht
  bei jedem Migrationsschritt ein halbes Dutzend fremder Tests.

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
