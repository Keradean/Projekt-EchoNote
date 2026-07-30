kann bei Absturz seine letzte Page verlieren — wird nicht durch das Format gelöst, sondern
durch das Schreibmodell (Invariante 3).

### whisper.cpp mit `large-v3-turbo`

whisper.cpp wird verwendet, weil es quantisierte Modelle ohne Python direkt als
Subprozess/FFI ausführt, auf CPU brauchbar schnell ist und Zeitstempel plus
Logprob-Confidence liefert. Die Alternativen: **faster-whisper (CTranslate2)** ist auf
GPU deutlich schneller, setzt aber eine Python-Laufzeit voraus — sie wäre für v1 ein
Bundling-Problem ohne Gegenwert auf dem CPU-Zielprofil; **Whisper (PyTorch)** ist
Referenz, aber ineffizient und auf CPU praktisch unbrauchbar; **Parakeet/NeMo** ist
englischzentriert und NVIDIA-gebunden; **Cloud-APIs** (Deepgram, Azure, Google)
verletzen Privacy-First und kommen allenfalls als ausdrückliches Opt-in in Frage.

*Revidiert durch Spike B:* Ursprünglich war faster-whisper als Desktop-Pfad vorgesehen.
Gemessen (CPU-only, 8 Threads) transkribiert `large-v3-turbo` mit **2,9× Echtzeit** bei
**2,0 GB** Peak-RAM, während `small` Fachbegriffe verstümmelt und in
Wiederholungsschleifen läuft. Damit trägt whisper.cpp v1 allein — und v1 kommt ohne
Python aus. `small` bleibt nur als Ultra-Low-Resource-Fallback mit Warnung.

### llama.cpp / GGUF mit Qwen2.5-7B

llama.cpp wird verwendet, weil es dieselbe Modellfamilie (GGUF) von der Server-GPU bis
zum ARM-Gerät trägt, quantisierte Modelle im RAM-Budget ausführt und ohne Daemon
einbettbar ist. Die Alternativen: **Ollama** ist ein Wrapper um llama.cpp mit besserer
Bedienbarkeit, aber Daemon-basiert und nicht einbettbar — es bleibt optional, nie
Voraussetzung; **ONNX Runtime** ist für autoregressive LLMs unhandlich (sinnvoll für
Hilfsmodelle wie Embeddings, VAD, OCR); **Transformers/PyTorch** ist zu schwer für die
Auslieferung.

*Untergrenze aus Spike A:* Qwen2.5-**3B** erfand in der Prüfung einen bestätigten
Klausurtermin und ist damit für „keine Halluzinationen" unbrauchbar. **7B** bestand;
gemessen ~37 s je Vorlesungszusammenfassung bei **7,9 GB** Peak-RAM. Die 7B-Klasse ist
deshalb harte Untergrenze, nicht Komfortwahl.

### GBNF statt JSON-Schema

Die Ausgabestruktur wird über eine **GBNF-Grammatik** erzwungen, nicht über die
JSON-Schema-Option von llama.cpp. Grund: `-j`/`-jf` ist in der eingesetzten
llama.cpp-Revision defekt — jedes Schema scheitert mit „Failed to initialize samplers".
GBNF funktioniert und leistet dasselbe: Eine Aussage ohne Quellenangabe ist syntaktisch
nicht erzeugbar. Die Grammatik deckelt zusätzlich die Anzahl der Aussagen je Lauf; ohne
diesen Deckel erzeugte das Modell bei großzügigem Token-Budget eine
Wiederholungsschleife (74 Aussagen aus 44 Sätzen), an der anschließend der
Verdichtungsschritt erstickte.

### Drift/SQLite mit FTS5

Drift wird verwendet, weil es einen relationalen SQLite-Unterbau mit generierter
Typsicherheit, versionierten Migrationen, FTS5-Volltextsuche und einem Pfad zu
SQLCipher/sqlite-vec in derselben Datei bietet. Die Alternativen: **Isar** hat einen
unsicheren Pflegestatus, was bei Priorität „Wartbarkeit" ein Risiko ist; **Hive** ist ein
Key-Value-Store und für dieses relationale Modell ungeeignet; **rohes sqflite**
funktioniert, kostet aber Typsicherheit und Migrationskomfort — genau das, was Drift
kapselt.

Wichtige Einschränkung aus der Praxis: Drifts `references()` erzeugt **keine**
DDL-Fremdschlüssel (es dient der typsicheren Join-API). Echte Constraints inklusive
CASCADE brauchen `customConstraint`, und SQLite prüft Fremdschlüssel nur mit
`PRAGMA foreign_keys = ON` pro Verbindung.

### Hybride Tokenisierung der Suche (unicode61 + trigram)

Beide Indizes werden verwendet, weil deutsche Fachsprache aus Komposita besteht: Wer
„Quantum" sucht, erwartet den Treffer in „Zeitquantum". Die Alternativen, an echten
deutschen Transkripten gemessen: **nur `unicode61`** liefert präzises Ranking und einen
kompakten Index, verfehlt aber genau diesen Kompositafall; **nur `trigram`** löst
Komposita und Umlaute, erzeugt jedoch Fehltreffer bei kurzen Anfragen (`Ohr` findet
`Rohr`), findet unter drei Zeichen gar nichts und hat ein schwächeres Ranking. Der Hybrid
kostet ~3× Indexgröße und zwei Schreibpfade — Letzteres wird durch Invariante 5
entschärft.

Bewusst benannte Grenzen: **`ß`/`ss` wird nicht gefaltet** („Masseinheit" findet
„Maßeinheit" nicht), es gibt kein Stemming, und semantische Suche ist nicht Teil von v1.

### Sequenzielles statt koresidentes Modell-Laden

Gemessen (VmHWM, CPU-only): Whisper `large-v3-turbo` **1804 MB**, Qwen2.5-7B-Q4
**7547 MB**. Sequenziell ergibt das 7,5 GB + ~3 GB für OS und Anwendung = **10,6 GB** von
16 GB; koresident wären es **12,4 GB** — zu nah an der Grenze, um auf dem Zielprofil
verlässlich zu sein. Der Ablauf ist deshalb: Whisper laden → transkribieren → **entladen**
→ LLM laden → zusammenfassen. Durchgesetzt wird das von einem `ModelManager`, unter dessen
Sperre beide Läufe stehen; der Nachweis gehört gemessen, nicht behauptet.

---

## 5. Zielhardware

Zwei Profile, und nur eines davon ist maßgeblich:

- **CEILING** (Entwicklungsmaschine): RTX 4080 16 GB VRAM, 16C/32T, 31 GiB RAM. Das ist
  die Obergrenze, **kein** Zielwert — Messungen darauf sind irreführend, wenn nicht
  explizit CPU-only und mit ~8 Threads gefahren wird.
- **FLOOR** (maßgeblich): **16 GB RAM, CPU-only, keine dedizierte GPU.** iGPU/Vulkan ist
  Bonus, nie Voraussetzung.

Das Pass-Kriterium lautet: korrektes, treues Ergebnis **offline auf dem FLOOR**.
Langsam oder asynchron ist ausdrücklich erlaubt — Echtzeit ist nicht gefordert, weil der
Ablauf (erst aufnehmen, danach transkribieren) ohnehin asynchron ist.

Was der FLOOR erzwingt: sequenzielles Modell-Laden statt Koresidenz; 7B als LLM-Obergrenze
*und* Untergrenze; `large-v3-turbo` statt eines größeren Modells; keine GPU-Abhängigkeit
im Code; kein Python-Bundle.

---

## 6. Bewusst nicht in v1

Kein Mangel, sondern der MVP-Schnitt: v1 soll zeigen, dass die Kette Aufnahme →
Transkript → Suche → belegte Zusammenfassung trägt. Alles, was diesen Beweis nicht
führt, ist verschoben.

| Nicht enthalten | Begründung der Abgrenzung |
|---|---|
| Verschlüsselung at rest (SQLCipher + libsecret) | Orthogonal zum Kernloop; beweist nichts über Aufnahme→Transkript→Zusammenfassung. **Erstes Ticket nach v1.** Bis dahin schützt die Dateisystemverschlüsselung des Systems. |
| RAG-Chat mit Quellen | Hoher Wert, aber erst sinnvoll, wenn Transkript, Index und LLM stabil stehen. |
| Karteikarten (SRS), Quiz | Bauen auf Wissensobjekten auf, die v1 nicht erzeugt. |
| Knowledge Extraction (Termine, Aufgaben, Definitionen), Kalender-Integration | Eigene, fehleranfällige Pipeline; setzt ein solides Transkript voraus. |
| Diarization (Sprechertrennung), Kapitelerkennung | Gehören in den GPU-/Sidecar-Pfad; für den Kernloop nicht nötig. |
| OCR, Tafelbild, PDF, Formeln → LaTeX | Zweiter Eingabekanal mit großem Aufwand. |
| Mehrstufige Zusammenfassungen | Eine Stufe muss zuerst zeigen, dass Treue überhaupt trägt. |
| Mobile, Windows, Installationspaket | v1 ist auf Linux-Desktop zugeschnitten; Paketierung ist ein eigenes Thema. |
| Synchronisation / Cloud | Widerspricht der lokalen Ausrichtung, solange kein E2E-Konzept steht. |
| PDF-/DOCX-/HTML-Export | MD und JSON decken Portabilität und Weiterverarbeitung ab. |
| Noise Reduction, Loudness-Normalisierung | Nur VAD-Gating; Verbesserung, nicht kernentscheidend. |

---

## 7. Installation und Start

**Ehrlicher Ist-Zustand:** Es gibt kein Installationspaket. Die Anwendung wird aus dem
Repository gebaut und gestartet. Die Modelle und die nativen Runtimes liegen bewusst
**außerhalb** des Repositories (~9,5 GB).

### Voraussetzungen

| Komponente | Anforderung |
|---|---|
| Flutter | 3.44.8 (stable) oder neuer, Dart-SDK ≥ 3.12 |
| Linux-Desktop-Toolchain | `clang`, `cmake`, `ninja-build`, `pkg-config`, GTK-3-Entwicklungspakete (`flutter doctor` prüft das) |
| ffmpeg | im `PATH` — für Mikrofonaufnahme (PulseAudio/PipeWire), Opus-Encoding und Dekodierung nach WAV |
| libmpv | für die Wiedergabe (`media_kit`) |
| whisper.cpp | CPU-only-Build, `build/bin/whisper-cli` |
| llama.cpp | CPU-only-Build, `build/bin/llama-cli` |
| Modelle | `ggml-large-v3-turbo.bin` (~1,5 GB), `ggml-silero-v5.1.2.bin` (~0,9 MB), `Qwen2.5-7B-Instruct-Q4_K_M.gguf` (~4,5 GB) |

Erwartet werden Runtimes und Modelle unter `~/echonote-spike-cache/`
(`llama.cpp/`, `whisper.cpp/`, `models/`); der Pfad ist über `ECHONOTE_MODEL_DIR`
überschreibbar. Ohne das VAD-Modell greifen nur die Whisper-internen Schwellen — dann
können Stille-Passagen wieder Phantomtext erzeugen.

Die Runtimes werden bewusst **ohne** `-DGGML_NATIVE=ON` gebaut, damit die Messungen nicht
versehentlich von AVX-512 der Entwicklungsmaschine profitieren:

```bash
cmake -B build -DGGML_CUDA=OFF -DGGML_NATIVE=OFF -DLLAMA_CURL=OFF \
      -DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release -j 8 --target llama-cli   # bzw. whisper-cli
```

### Starten

```bash
flutter pub get
cd apps/desktop && flutter run -d linux
```

Der Speicherort ist über `ECHONOTE_STORAGE_DIR` wählbar (Standard: `~/EchoNote`); dort
liegen `echonote.sqlite`, `audio/<aufnahme-id>/` und `export/`.

```bash
cd apps/desktop && flutter build linux --release
ECHONOTE_STORAGE_DIR=$HOME/EchoNote ./build/linux/x64/release/bundle/echonote
```

### Tests

```bash
dart analyze                                   # muss "No issues found!" melden
cd packages/<paket> && dart test               # reine Dart-Pakete
cd apps/desktop && flutter test                # Widget- und Anwendungstests
```

Integrationstests laufen gegen die echte Linux-Anwendung und brauchen ein Gerät
(`-d linux`); sie decken den Sprung zur Audiostelle, die Suche, den Weg von einer
Summary-Aussage zum Ton, Export/Löschen und die Aufnahme am echten Mikrofon ab. Der
Zusammenfassungs-Test lädt dabei echte Modelle und läuft einige Minuten.

---

## 8. Projektstatus

v1 ist **funktional vollständig** (M0–M8) und befindet sich in der Eigenerprobung.
182 automatisierte Tests sowie fünf Integrationstestdateien gegen die echte Anwendung
laufen grün.

Gemessene Abnahmewerte aus den Modulen (Details in `docs/architecture/v1-backlog.md`):

- Aufnahme: Kill-Test und 2-Stunden-Dauerlauf bestanden (synthetische Quelle, echter
  ffmpeg-Encoder); Mikrofonlauf bisher nur über Sekunden.
- Transkription: gemessene Modellsequenz, nachgewiesene VAD-Wirkung, Wiederaufnahme der
  Warteschlange nach Neustart.
- Zusammenfassung am echten Vorlesungstranskript: Verwerfungsquote **25,8 %** in der
  Map-Phase, **12,5 %** in der Verdichtung; alle Belege innerhalb ihres eigenen
  Abschnitts; Modell nach dem Lauf entladen.
- Der Weg von einer Aussage zur Audiostelle wurde akustisch gegengeprüft: Die
  angesprungene Stelle wurde erneut transkribiert und mit dem Quellsatz verglichen
  (100 % Wortdeckung).

**Offene Abnahmen — keine Programmierung, sondern Nutzung:**

1. Ein echter Mikrofonlauf über 20–30 Minuten. Der Dauerlauf war synthetisch; die
   Taktung echter Aufnahmehardware verhält sich anders, und der aussagekräftige Punkt
   liegt am **Ende** einer langen Aufnahme (Zeitachse gegen Wanduhr).
2. Regelmäßige Eigennutzung an echten Vorlesungen. Ob die verdichteten Aussagen zum
   Lernen ausreichen, entscheidet die Nutzung — nicht ein Test. Sollte die Ausbeute zu
   dünn sein, wird die **Verdichtung** gelockert, nicht das Grounding-Tor.

Ein Diagnose-Panel ist vorgesehen, sobald es beim Nutzen vermisst wird — nicht vorher.

---

## 9. Dokumentation

| Datei | Inhalt |
|---|---|
| `docs/architecture/00-MVP-SCOPE.md` | v1-Schnitt, Nicht-Ziele, Erfolgskriterien |
| `docs/architecture/B-technologieentscheidungen.md` | Alle Technologieentscheidungen im Schema Problem → Anforderungen → Optionen → Empfehlung → Begründung |
| `docs/architecture/v1-backlog.md` | Module M0–M8 mit den **gemessenen** Abnahmeergebnissen |
| `docs/architecture/M6-grounding-konzept.md` | Aufbau und Grenzen des Grounding-Tors |
| `spikes/PHASE-1-SUMMARY.md` | Risiko-Spikes und die daraus revidierten Annahmen |
| `CLAUDE.md` | Arbeitsanweisungen, Invarianten, bekannte Umgebungsfallen |

Dokumentation und Commit-Nachrichten sind auf Deutsch.
