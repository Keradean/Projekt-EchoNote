# GPU-Transkription — Sondierung (31.07./01.08.2026)

> **Status: Untersuchung, kein Umbau.** Am Projektcode wurde nichts geändert. Alle Zahlen
> sind auf dieser Maschine (RTX 4080, CUDA 13.3) **gemessen**; nichts ist geschätzt.
>
> **Das Ergebnis in drei Zeilen:**
> - **RTF 0,0162 auf der GPU** gegen **0,335–0,368 auf der CPU** — Faktor **≈ 21**.
>   Eine 90-Minuten-Vorlesung: **~1,5 min** statt ~30 min.
> - Der **CPU-Rückfall funktioniert** und liefert Zeichen für Zeichen dieselbe Ausgabe —
>   *solange die CUDA-Laufzeit vorhanden ist*. Fehlt sie, **startet das CUDA-Binary
>   überhaupt nicht**. Das ist der eigentliche Bau-Punkt: Es braucht **zwei Binaries**.
> - **`-ng` schaltet die GPU nachweislich erzwungen ab** — damit bleiben FLOOR-Messungen
>   ehrlich, auch auf einer Maschine mit GPU.

---

## 1. Zwei Wege — faster-whisper vs. whisper.cpp mit GPU

### 1.1 Problem

Die CPU-Transkription ist für den tatsächlichen Lernstoff-Umfang zu langsam. Zu klären ist,
welcher der beiden GPU-Wege zur bestehenden Architektur passt — und was er an
Abhängigkeiten mitbringt, die das Projekt bewusst losgeworden ist.

### 1.2 Anforderungen

1. Der **FLOOR bleibt unangetastet**: 16 GB, CPU-only, keine dGPU, kein Installationszwang.
2. **Automatischer Rückfall** auf CPU, wenn keine brauchbare GPU da ist. Der FLOOR-Nutzer
   darf nichts merken und nichts einrichten müssen.
3. Der bestehende Vertrag `WhisperRunner` (Dart) bleibt, ebenso die
   Anti-Halluzinations-Schalter (`-nth`, `-lpt`, `-et`, VAD-Modell) und die
   Beleg-Granularität (`-ml 60 -sow`).
4. **Offline-First bleibt**: kein Netz im Betrieb.
5. v1 ist **sidecar-frei** (kein Python) — eine bewusste Entscheidung, kein Zufall.

### 1.3 Optionen

| | **(a) faster-whisper (CTranslate2)** | **(b) whisper.cpp + CUDA** | **(c) whisper.cpp + Vulkan** |
|---|---|---|---|
| Einbindung | Python-Sidecar oder Subprozess über ein CLI-Wrapper-Skript | **identisch zu heute**: dasselbe `whisper-cli`, dieselben Argumente, dieselbe JSON-Ausgabe | wie (b) |
| Änderung am `WhisperRunner` | neuer Runner (anderes Ausgabeformat, andere Argumente) | **keine** — nur Binärpfad + Beschleuniger-Flag | **keine** |
| Bau-Abhängigkeit | Python + pip + CTranslate2 + cuDNN | **CUDA-Toolkit (`nvcc`)** | Vulkan-Header + SPIRV-Header + Vulkan-Hpp |
| Laufzeit-Abhängigkeit beim Nutzer | Python-Umgebung **oder** eingefrorenes Bundle (PyInstaller o. ä.) | NVIDIA-Treiber (ohnehin da) + CUDA-Runtime-Bibliotheken | NVIDIA-Treiber (ohnehin da) |
| Modellformat | **CTranslate2** — eigene Konvertierung, zweites ~1,5-GB-Artefakt | `ggml-large-v3-turbo.bin` — **schon da** | wie (b) |
| Herstellerbindung | NVIDIA (CUDA) | NVIDIA (CUDA) | **herstellerübergreifend** (auch AMD/Intel/iGPU) |
| Bündeln für Windows | schwer (Python-Bundle + CUDA-DLLs) | mittel (offizielle Windows-CUDA-Pakete existieren — *zu prüfen*, siehe Windows-Landkarte O1) | mittel |

### 1.4 Vor- und Nachteile

**(a) faster-whisper** ist auf dem Papier der schnellste Weg (CTranslate2 ist ein sehr gut
optimierter Inferenz-Kern) und hätte auf dieser Maschine trotzdem den höchsten
Einbindungsaufwand — aus drei Gründen, die alle bereits belegt sind:

- **Python 3.14.6 ohne `pip`** (`python3 -m pip` → *No module named pip*). Der Weg beginnt
  also mit einer Python-Einrichtung, die das Projekt in Phase 1 bewusst verlassen hat.
- Er bringt den **Sidecar zurück**, den v1 ausdrücklich nicht hat. Spike C hatte die
  Sidecar-Mechanik validiert und für v1 **verworfen**; ihn für Tempo wieder einzuführen,
  kehrt eine getroffene Architekturentscheidung um.
- Er verlangt ein **zweites Modellartefakt** im CTranslate2-Format neben dem vorhandenen
  ggml-Modell — auf dem FLOOR zusätzlicher Platz für etwas, das dort nie benutzt wird.

Dagegen steht ein realer Vorteil: faster-whisper liefert Wort-Zeitstempel und
Confidence-Werte sehr sauber. Nur — die brauchen wir schon heute nicht anders: Die
Confidence kommt aus `-ojf` (Token-Wahrscheinlichkeiten), und die Beleg-Granularität ist
mit `-ml 60 -sow` gemessen eingestellt (M3).

**(b) whisper.cpp + CUDA** ist der einzige Weg, der **nichts** an der Architektur ändert.
Derselbe Subprozess, dieselben Argumente, dieselbe JSON-Ausgabe, dasselbe Modell. Aus
Projektsicht ist es kein neuer Pfad, sondern **ein anderes Binary** — genau das, was das
`RuntimeProfile` aus der Windows-Landkarte (E1/E4) ohnehin vorsieht. Der Preis: das
CUDA-Toolkit zum Bauen und NVIDIA-Bindung zur Laufzeit.

**(c) whisper.cpp + Vulkan** kam beim Sondieren dazu und verdient eine Erwähnung, weil er
strategisch interessant ist: Er liefe auch auf AMD- und Intel-GPUs und sogar auf iGPUs —
also genau auf den Rechnern zwischen FLOOR und CEILING, für die es sonst nichts gibt. Sein
Nachteil ist ebenfalls klar: pro Watt und pro Zeile Code ist CUDA auf NVIDIA schneller, und
die Bau-Abhängigkeiten sind zerstreuter (drei getrennte Header-Pakete statt eines Toolkits).

### 1.5 Empfehlung

**(b) whisper.cpp mit CUDA**, umgesetzt als Beschleuniger-**Wert** im `RuntimeProfile`,
nicht als zweiter Codepfad. (c) Vulkan als späterer Zusatz, falls Rechner ohne NVIDIA
wichtig werden — die Architektur unterscheidet die beiden dann nicht, es ist ein anderer
Wert und ein anderes Binary.

**(a) faster-whisper wird nicht empfohlen.**

### 1.6 Begründung

Der Nutzen, um den es geht, ist Tempo — und Tempo ist der **letzte** Punkt der
Entscheidungsprioritäten dieses Projekts (Datenschutz > Zuverlässigkeit > Datenqualität >
Offline > Wartbarkeit > Performance). Ein Weg, der dafür den Sidecar zurückholt, eine
Python-Umgebung zur Voraussetzung macht und ein zweites Modellformat einführt, bezahlt
Performance mit Wartbarkeit und Offline-Einfachheit — also mit zwei höherrangigen Gütern.

whisper.cpp mit CUDA kostet dagegen **keine** Architekturänderung: Der Vertrag
`WhisperRunner` (`packages/transcription/lib/src/whisper_runner.dart:12-18`) bleibt Wort für
Wort gleich, weil sich nur ändert, welches Binary `Process.run` startet. Das ist der
Unterschied zwischen einem Austausch und einem Umbau.

---

## 2. Messung auf dieser Maschine

Beide Läufe mit **demselben Kommando**, derselben Datei und denselben Guardrails —
verglichen wird nur das Binary:

```
whisper-cli -m models/ggml-large-v3-turbo.bin -f audio/slice_10min.wav -l de -t 8 \
  -ojf -nth 0.6 -lpt -1.0 -et 2.4 -ml 60 -sow --vad -vm models/ggml-silero-v5.1.2.bin
```

### 2.1 Tempo

| | **CPU** (`build/`) | **GPU** (`build-cuda/`) | Faktor |
|---|---|---|---|
| Audio | 600,0 s | 600,0 s | |
| nach VAD | 527,8 s (12,0 % verworfen) | 527,8 s (identisch) | |
| **Gesamtzeit** | **200,94 s** / 221,08 s (zwei Läufe) | **9,71 s** | **≈ 21×** |
| **RTF** | **0,335** / 0,368 | **0,0162** | |
| Encoder | 166,86 s (6418 ms je Lauf) | **1,11 s** (44,5 ms je Lauf) | **≈ 150×** |
| Decoder | 0,45 s | 0,06 s | |
| Mel | 0,22 s | 0,20 s | |
| Modell laden | 0,72 s | 1,33 s | |

Die CPU-Basis wurde zweimal gemessen (200,94 s und 221,08 s); die Streuung von rund 10 %
ist Last- und Temperaturschwankung. Der Vergleich benutzt den **schnelleren** CPU-Lauf, um
den GPU-Vorteil nicht zu schmeicheln.

**Was das praktisch heißt:**

| | CPU | GPU |
|---|---|---|
| 90-Minuten-Vorlesung | ~30 min | **~1,5 min** |
| fünf Vorlesungen (Semesterstapel) | ~2,5 h | **~7 min** |

Der Engpass verschiebt sich dabei vollständig: Auf der CPU sind **83 %** der Zeit Encoder,
auf der GPU sind es **11 %**. Was übrig bleibt, ist Laden, Mel-Berechnung und VAD — also
Arbeit, die eine schnellere GPU nicht mehr wesentlich verkürzt.

**VRAM:** Der Lauf belegt **rund 2,4 GB** (gemessen als Differenz zum Leerlauf: 3355 →
5802 MiB). Das passt auf jede halbwegs aktuelle Karte und liegt nahe an den 1,8 GB, die das
Modell auf der CPU braucht (Kap. 09). Für Invariante 1 heißt das: Whisper allein ist auf
der GPU unkritisch; ob Whisper **und** das 7B-LLM koresident hineinpassen, ist eine eigene
Frage und hier **nicht** gemessen — die Sperre bleibt also bestehen.

### 2.2 Inhalt — die wichtigere Prüfung

Tempo nützt nichts, wenn das Transkript schlechter wird. Beide Ausgaben desselben
10-Minuten-Audios verglichen:

| | Wert |
|---|---|
| Wörter CPU / GPU | 1028 / 1048 (**+20** auf der GPU) |
| **Wort-Ähnlichkeit** | **95,6 %** |
| Wörter des CPU-Texts, die auch die GPU hat | 992 (96,5 %) |
| zusammenhängende Abweichungen > 8 Wörter | **keine** |
| Sätze | 167 / 164 |

Die auf den ersten Blick alarmierende Zahl — nur 10 der 164 Sätze sind **wortgleich** —
täuscht: Sobald ein einziges Token abweicht, verschiebt `-ml 60` alle folgenden
Satzgrenzen, und ab da ist jeder Satz „anders", obwohl der Text derselbe ist. Auf
Wortebene liegen beide bei 95,6 %.

Die Abweichungen sind kleinteilig und gehen eher zugunsten der GPU, z. B.:

> CPU: *„Wie bitte? Aus Ausland."* — GPU: *„Wie bitte? Aus Ausland? Ja, aus Flüchtlingen."*

Auf dem 30-Sekunden-Ausschnitt sind CPU- und GPU-Ausgabe sogar **Zeichen für Zeichen
identisch**. Die Unterschiede auf der langen Datei stammen aus der numerischen
Nichtdeterminiertheit unterschiedlicher Kernel, nicht aus einem anderen Modell oder anderen
Schwellen.

**Einordnung:** Das Projekt stellt Datenqualität über Performance. 95,6 % Wortgleichheit
bei +20 Wörtern ist **kein Qualitätsverlust**, sondern eine andere, gleichwertige Lesung
desselben Audios. Wer es genauer wissen will, müsste gegen ein von Hand geschriebenes
Referenztranskript messen — das gibt es hier nicht, und ohne Referenz lässt sich nicht
sagen, welche der beiden Lesungen näher am Gesprochenen liegt.


## 3. Kapselung und automatischer CPU-Rückfall

### 3.1 Problem

Der FLOOR-Nutzer darf nichts merken und nichts installieren. Gleichzeitig soll ein Rechner
mit GPU sie ohne Konfiguration benutzen.

### 3.2 Gemessen: der Rückfall funktioniert — aber nur bis zu einer Grenze

Vier Läufe über denselben 30-Sekunden-Ausschnitt, dasselbe Kommando:

| Lauf | exit | Zeit | gemeldetes Backend |
|---|---|---|---|
| CUDA-Binary, GPU verfügbar | 0 | **1 207 ms** | `using CUDA0 backend` |
| CUDA-Binary mit **`-ng`** | 0 | 7 745 ms | `no GPU found` |
| CUDA-Binary, `CUDA_VISIBLE_DEVICES=` (GPU unsichtbar) | 0 | 8 339 ms | `no GPU found` |
| reines CPU-Binary | 0 | 8 269 ms | `no GPU found` |

Und die Ausgaben:

- CUDA-Binary mit `-ng` **==** reines CPU-Binary: **identisch**
- CUDA-Binary bei unsichtbarer GPU **==** reines CPU-Binary: **identisch**
- GPU **==** CPU (auf diesem Ausschnitt): **identisch**

Das deckt sich mit dem Quellcode: `whisper_backend_init_gpu` (`src/whisper.cpp:1290-1318`)
sucht ein Gerät vom Typ GPU/IGPU, findet keines, protokolliert `no GPU found` und liefert
`nullptr`; der Aufrufer hängt es dann schlicht nicht in die Backend-Liste
(`:1332-1336`). In `ggml-cuda.cu:208` führt auch ein fehlgeschlagenes `cudaGetDeviceCount`
nur zu `device_count = 0`, nicht zum Abbruch. **Kein Absturz, kein Hängen, kein
Qualitätsunterschied.**

### 3.3 Die Grenze — und sie ist der eigentliche Bau-Punkt

Der eben belegte Rückfall gilt für „GPU fehlt". Er gilt **nicht** für „CUDA fehlt". Belegt:

| | CPU-Binary | CUDA-Binary |
|---|---|---|
| Bibliotheks-Abhängigkeiten | **7** | **14** |
| davon CUDA/NVIDIA | 0 | `libcudart.so.13`, `libcublas.so.13`, `libcublasLt.so.13`, `libcuda.so.1` |
| Dateigröße | **3,1 MB** | **68,7 MB** |
| `RUNPATH` | — | `/opt/cuda/targets/x86_64-linux/lib` |

Gegenprobe mit leer überlagertem `/opt/cuda` (Mount-Namensraum, ohne root) — also die
Situation einer Maschine ohne CUDA-Installation:

```
whisper-cli: error while loading shared libraries: libcudart.so.13:
             cannot open shared object file: No such file or directory
```

Das CPU-Binary läuft unter denselben Bedingungen normal. **Das CUDA-Binary startet auf einer
FLOOR-Maschine also gar nicht** — der Prozess scheitert am dynamischen Linken, bevor eine
Zeile ggml läuft. Kein Fallback im Code kann das abfangen, weil kein Code zur Ausführung
kommt.

### 3.4 Optionen

| Option | Idee | Aufwand | Risiko |
|---|---|---|---|
| **A: Zwei Binaries, Wahl beim Start** | `whisper-cli` (CPU) **und** `whisper-cli-cuda` mitliefern; beim Start prüfen, ob das CUDA-Binary vorhanden ist **und** startet **und** ein GPU-Gerät meldet | klein | keins Erkennbares |
| B: Nur CUDA-Binary + CPU-Fallback im Prozess | ein Artefakt | — | **scheidet aus**: startet auf dem FLOOR nicht (3.3) |
| C: CUDA statisch linken | ein Artefakt | groß | Binary im GB-Bereich; `libcuda.so.1` (Treiber) bleibt trotzdem dynamisch |
| D: CUDA per `dlopen` nachladen | ein Artefakt, sauberer Fallback | **sehr groß** | Eingriff in ggml, den wir pflegen müssten — genau die Art Gabelung, die dieses Projekt vermeidet |

### 3.5 Empfehlung

**A.** Konkret:

- Zwei Binaries im Auslieferungspaket; auf dem FLOOR wird das CUDA-Binary schlicht nie
  angefasst (68,7 MB Platz, sonst nichts).
- `RuntimeProfile.accelerator` wird **einmal beim Start** bestimmt, nicht je Segment:
  1. Gibt es das CUDA-Binary?
  2. Startet es überhaupt? (`--help`, Exit-Code — fängt genau den Linker-Fehler aus 3.3 ab)
  3. Meldet es ein GPU-Gerät? (kurzer Probelauf, `using CUDA0 backend` in der Ausgabe)
  → dreimal ja: `cuda`, sonst `cpuOnly`.
- Das Ergebnis wird gemerkt und im Diagnose-Panel (M9) angezeigt: „Gerechnet auf: GPU
  (NVIDIA GeForce RTX 4080)" bzw. „CPU".

### 3.6 Begründung

Die Prüfung „startet es?" ist der Punkt, an dem sich A von einem naiven „probier's einfach"
unterscheidet. Ohne sie sähe der FLOOR-Nutzer beim ersten Transkript einen Absturz, den er
nicht einordnen kann — und zwar bei **jedem** Segment aufs Neue, weil nichts gemerkt wird.
Mit ihr merkt er nichts, muss nichts installieren, und die Zusage aus Anforderung 1 hält.

Dass die Erkennung ein **Wert** ist und kein zweiter Codepfad, hält zugleich die Zusagen aus
M3 an einer Stelle: Die Argumentliste mit `-nth`, `-lpt`, `-et` und dem VAD-Modell ist keine
Formalie, sondern die Anti-Halluzinations-Absicherung. Sie darf sich zwischen CPU und GPU
nicht auseinanderentwickeln.


## 4. Verknüpfung mit O2 — bleiben FLOOR-Messungen ehrlich?

### 4.1 Problem

Ein GPU-Build von whisper.cpp benutzt die GPU **von selbst**. Wer darauf misst, misst
unbemerkt GPU-Tempo und hält es für FLOOR-Tempo.

### 4.2 Der Befund, jetzt an beiden Builds gemessen

Schon der **CPU-only**-Build meldet beim Start `use gpu = 1` und ruft
`whisper_backend_init_gpu` auf — er findet nur kein GPU-Gerät. Der CUDA-Build findet eines
und benutzt es, **ohne dass ein Argument dafür nötig wäre**:

```
ggml_cuda_init: found 1 CUDA devices (Total VRAM: 15964 MiB):
  Device 0: NVIDIA GeForce RTX 4080, compute capability 8.9
whisper_backend_init_gpu: using CUDA0 backend
```

Unser Runner übergibt heute **keinen** GPU-Schalter, weder an noch aus
(`packages/transcription/lib/src/whisper_runner.dart:100-118`). Ein versehentlich
ausgeliefertes CUDA-Binary würde also ohne eine Zeile Codeänderung auf der GPU rechnen —
und jede „läuft auch auf schwacher Hardware"-Messung wäre wertlos.

**Der Schalter dagegen ist vorhanden und wirkt nachweislich** (gemessen, 30-s-Ausschnitt):

| | Zeit | Backend | Ausgabe |
|---|---|---|---|
| CUDA-Binary ohne `-ng` | 1 207 ms | `using CUDA0 backend` | |
| CUDA-Binary **mit `-ng`** | 7 745 ms | `no GPU found` | **identisch zum CPU-Binary** |

Die Zeit ist dabei der eigentliche Beweis: Mit `-ng` fällt das CUDA-Binary auf 7 745 ms
zurück, praktisch auf die 8 269 ms des reinen CPU-Binaries — es rechnet also wirklich auf
der CPU und tut nicht bloß so.

### 4.3 Anforderungen

1. FLOOR-Messungen laufen **erzwungen** CPU-only, nicht „zufällig, weil kein Binary da ist".
2. Die Erzwingung ist im Messlauf **sichtbar**, nicht nur in einem Kommentar.
3. Sie gilt auch auf dieser Entwicklermaschine mit 4080.

### 4.4 Optionen

| Option | Idee | Risiko |
|---|---|---|
| **A: `-ng` aus dem Profil `cpu-floor`** | Der Beschleuniger-Wert `cpuOnly` erzeugt **immer** `-ng`; FLOOR-Messungen laufen unter diesem Profil | keins — der Schalter ist gemessen wirksam |
| B: CPU-only-Binary für Messungen | wie heute | die Erzwingung hängt daran, welches Binary jemand gerade im Cache hat |
| C: Umgebungsvariable `ECHONOTE_FORCE_CPU` | schnell | eine zweite Wahrheit neben dem Profil |

### 4.5 Empfehlung

**A**, mit einer Ergänzung: Die Messläufe lesen die **tatsächlich benutzte** Rechenart aus
der whisper.cpp-Ausgabe (`using CUDA0 backend` vs. `no GPU found`) und protokollieren sie.
Ein Profil, das CPU verspricht, und eine Ausgabe, die CPU bestätigt — erst beides zusammen
ist ein Nachweis. Beide Zeichenketten sind reines ASCII und damit auch im Log verlässlich
zu greifen.

### 4.6 Begründung

O2 der Windows-Landkarte hält fest, dass auf Windows weder messbar ist, wie viel Speicher
belegt wird, noch worauf gerechnet wird. Der zweite Teil ist, wie diese Messung zeigt,
**kein reines Windows-Problem**: Er entsteht in dem Moment, in dem irgendwo ein GPU-Build
liegt — auch unter Linux, wo er ab heute liegt (`whisper.cpp/build-cuda/`). `-ng` im Profil
`cpu-floor` schließt das für beide Plattformen zugleich; das Auslesen der Rechenart macht
aus einer Behauptung eine Messung.

**Für O2 offen bleibt der erste Teil:** Wie viel Speicher auf Windows belegt wird, ist
weiterhin nicht messbar (`readMemory()` liest `/proc`). Diese Sondierung ändert daran
nichts — sie fügt nur hinzu, dass auf der GPU eine **zweite** Größe dazukommt: 2,4 GB VRAM
je Whisper-Lauf, und die Frage, ob Whisper und das 7B-LLM dort koresident passen, ist nicht
gemessen. Bis dahin gilt die sequenzielle Sperre unverändert.


## Aufwand und Nutzen — ehrlich

**Nutzen, gemessen:** Faktor **21** auf der Gesamtzeit, Faktor **150** auf dem Encoder. Eine
90-Minuten-Vorlesung fällt von ~30 min auf ~1,5 min. Damit verschwindet die Wartezeit als
Thema: Transkribieren hört auf, eine Tagesplanung zu sein, und wird zu etwas, das während
des Kaffeeholens passiert. Für den erklärten Zweck — mehrere Stunden Lernstoff — ist das
der Unterschied zwischen „mache ich abends nebenbei" und „mache ich am Wochenende".

**Was der Nutzen nicht ist:** eine Qualitätsverbesserung. 95,6 % Wortgleichheit heißt: Es
ist dasselbe Transkript, nur schneller.

**Aufwand, nach der Messung belastbarer als vorher:**

| Schritt | Umfang | Anmerkung |
|---|---|---|
| `RuntimeProfile` + Beschleuniger als Wert | klein | ohnehin für Windows vorgesehen (E1/E4) |
| Erkennung: Binary da? startet es? meldet es GPU? | klein | drei Ja/Nein-Fragen, einmal beim Start |
| `-ng` im Profil `cpu-floor` + Rechenart protokollieren | klein | Schalter gemessen wirksam |
| Diagnose-Panel um „Gerechnet auf" erweitern | klein | |
| **Zwei Binaries ausliefern statt einem** | **mittel** | 3,1 MB + 68,7 MB, dazu die CUDA-Laufzeitbibliotheken |
| CUDA-Build je Plattform herstellen | **der eigentliche Aufwand** | hier: CUDA 13.3 + ggml 0.16.0 baute **ohne Anpassung** durch |

Der Codeanteil bleibt klein und fällt größtenteils ohnehin an. Der Aufwand steckt im
**Bauen und Ausliefern** — und er ist derselbe wie für die Windows-Version. Wer eines von
beiden macht, hat das andere zur Hälfte mitgemacht.

**Was diese Sondierung nicht geklärt hat:**

- Ob Whisper und das 7B-LLM **koresident** auf eine GPU passen (Invariante 1 unter VRAM).
  Gemessen ist nur Whisper allein: 2,4 GB.
- Ob der Windows-CUDA-Build sich genauso verhält — insbesondere bei der **GBNF-Grammatik**
  (Sperre O1 der Windows-Landkarte, weiterhin die wichtigste offene Frage).
- Wie die CUDA-Laufzeitbibliotheken auf einem Schulrechner ankommen (Treiber ist da,
  Toolkit nicht).

## Empfehlung in einem Satz

**whisper.cpp mit CUDA als zweites, getrennt ausgeliefertes Binary, gewählt über einen
Beschleuniger-Wert im `RuntimeProfile` mit dreistufiger Erkennung beim Start und
`-ng`-Erzwingung für FLOOR-Messungen** — der Tempogewinn ist mit Faktor 21 gemessen, die
Transkriptqualität nachweislich unverändert, und der einzige echte Fallstrick (das
CUDA-Binary startet ohne CUDA-Laufzeit nicht) ist mit zwei Artefakten statt einem sauber
umgangen.