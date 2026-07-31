# Windows-Portierbarkeit — Sondierung (31.07.2026)

> **Status: Untersuchung, kein Umbau.** Es wurde nichts geändert. Zweck ist eine Landkarte
> der plattformgebundenen Stellen, damit die restlichen Linux-Features so gebaut werden,
> dass Windows später ein **Austausch** ist und kein Umbau.
>
> Grundlage ist der Stand nach M10. Alle Fundstellen sind mit `Datei:Zeile` belegt; wo eine
> Aussage von externen Projekten abhängt (Windows-Builds von whisper.cpp/llama.cpp,
> ffmpeg-Demuxer), steht sie ausdrücklich als **zu prüfen** und nicht als Tatsache.

## Das Ergebnis in einem Absatz

Die gute Nachricht steht in der Architektur: Der crash-sichere Kern der Aufnahme
(`SegmentWriter`) kennt kein Betriebssystem — er nimmt `Uint8List`-Blöcke entgegen und
schreibt Dateien. Die Grenze, an der Windows ansetzen müsste, existiert bereits als
`PcmSource` (`packages/audio_engine/lib/src/pcm_source.dart:24`). Die schlechte Nachricht
ist nicht die Aufnahme, sondern die **Streuung**: `ffmpeg` wird an drei Stellen unabhängig
voneinander mit dem Vorgabewert `'ffmpeg'` gesucht, die Modell-Binärpfade werden in
`config.dart` zusammengesetzt und tragen weder `.exe` noch eine Vorstellung von GPU, und an
genau einer Stelle wird ein vom Betriebssystem gelieferter Pfad an `/` zerlegt
(`segment_writer.dart:279`) — das ist unter Windows ein stiller Datenfehler, kein Absturz.

| Bereich | Aufwand Windows | Risiko | Grenze schon vorhanden? |
|---|---|---|---|
| Crash-sicheres Schreibmodell (Scratch/fsync/Rollover) | keiner | — | ja, sauber |
| Mikrofon-Eingang | mittel | mittel | **ja** (`PcmSource`) |
| Opus-Encoding + Opus→WAV für Whisper | klein | klein | teilweise (`OpusEncoder` ja, Whisper-Decode nein) |
| Modell-Runtimes (whisper.cpp/llama.cpp) | mittel | mittel | nein — Pfade und Flags fest verdrahtet |
| GPU (CUDA) auf dem Schulrechner | mittel | **hoch** (Invariante 1 gilt anders) | nein |
| Pfade/Speicherorte/`HOME` | klein | **hoch** (still falsch statt laut kaputt) | nein |
| Flutter-Windows-Target | klein | klein | — |
| Wiedergabe (media_kit/libmpv) | klein | klein | ja (Paketwechsel) |
| SQLite/FTS5-Bereitstellung | klein | mittel | nein |
| Speichermessung (`/proc`) | klein | klein (degradiert sauber) | ja (`null`-Rückgabe) |

---

## 1. Audioaufnahme

### 1.1 Problem

Die Aufnahme ist der Teil, bei dem ein Fehler **Material vernichtet** statt nur zu nerven.
Sie hängt heute an zwei Linux-Eigenheiten: dem PulseAudio-Demuxer von ffmpeg und der
Annahme, dass `ffmpeg` im `PATH` liegt. Zu klären ist, wie tief diese Bindung reicht — ob
sie den crash-sicheren Kern berührt oder nur die Quelle davor.

### 1.2 Anforderungen

1. Das Schreibmodell aus M2 (Invariante 3) bleibt **unangetastet**: rohes PCM im Scratch,
   `fsync` im Sekundentakt, unveränderliche `part_NNNN.opus`, Wiederherstellung beim Start.
2. Lückenlosigkeit (Invariante 2): kein VAD, kein Verwerfen, keine Zeitachsen-Verschiebung.
3. Format unverändert: **s16le, 16 kHz, mono** (`pcm_source.dart:12-20`) — das ist zugleich
   das Whisper-Eingabeformat.
4. Geräteauswahl muss auf Windows benennbar sein; „default" gibt es dort so nicht.
5. Der Austausch darf **eine** Klasse betreffen, nicht die Kette.

### 1.3 Fundstellen

| Ort | Was daran Linux ist |
|---|---|
| `packages/audio_engine/lib/src/pcm_source.dart:41` | `'-f', 'pulse', '-i', device` — PulseAudio/PipeWire-Demuxer |
| `packages/audio_engine/lib/src/pcm_source.dart:31` | `device = 'default'`, `ffmpegPath = 'ffmpeg'` (PATH-Annahme) |
| `packages/audio_engine/lib/src/pcm_source.dart:39` | `Process.start('ffmpeg', …)`, PCM über stdout |
| `packages/audio_engine/lib/src/pcm_source.dart:57` | `p.kill(ProcessSignal.sigterm)` |
| `packages/audio_engine/lib/src/opus_encoder.dart:15,25` | zweiter, unabhängiger ffmpeg-Aufruf (`libopus`) |
| `apps/desktop/lib/di.dart:77-78` | `FfmpegPcmSource()` / `FfmpegOpusEncoder()` **ohne Parameter** — hier wird die Plattform festgelegt |

**Wie der crash-sichere Teil damit verzahnt ist — die eigentliche Antwort:** gar nicht.
`AudioRecordingController` bekommt Quelle und Encoder von außen
(`recording_controller.dart:19-27`); `SegmentWriter.add(Uint8List)`
(`segment_writer.dart:117`) sieht nur Bytes. Das Scratch-Öffnen (`:88`), das
`writeFrom`/`flush` im Sekundentakt (`:126-135`), das Finalisieren (`:146-175`) und die
Wiederherstellung (`:242-275`) benutzen ausschließlich `dart:io`-Datei-APIs. **Der Kern ist
bereits portabel.** Windows berührt nur die Quelle davor und den Encoder dahinter.

Eine Ausnahme, und sie ist ernst: `segment_writer.dart:279`

```dart
final name = path.split('/').last; // seg_0003.pcm
final digits = name.replaceAll(RegExp(r'[^0-9]'), '');
```

Der Pfad stammt aus `Directory.listSync()` (`:246-251`), kommt unter Windows also mit `\`.
`split('/')` liefert dann den **ganzen** Pfad, und `[^0-9]` zieht die Ziffern aus
`C:\Users\…\rec-1753…\.scratch\seg_0003.pcm` zusammen. Ergebnis: eine irrsinnige
Segmentnummer, kein Fehler, keine Ausnahme — die Wiederherstellung nach einem Absturz
schriebe `part_17531234560003.opus`. Genau die Fehlerklasse, die dieses Projekt schon
zweimal getroffen hat: nichts stürzt ab, es stimmt nur nicht.

### 1.4 Optionen für den Windows-Eingang

| Option | Mechanik | Aufwand | Risiko |
|---|---|---|---|
| **A: ffmpeg `-f dshow`** | `-f dshow -i audio="Mikrofon (Realtek…)"`, sonst identischer Aufruf | klein | Gerätenamen sind lokalisiert und müssen aufgelistet werden (`-list_devices true`) |
| B: ffmpeg WASAPI | wäre der modernere Windows-Pfad | ? | **Mainline-ffmpeg hat u. W. keinen WASAPI-*Input*-Demuxer — zu prüfen**, sonst Sackgasse |
| C: Flutter-Plugin (`record` o. ä.) | natives Capture ohne Subprozess | mittel | liefert häufig fertige Container (WAV/AAC) statt eines PCM-**Stroms**; Backpressure und Blockgröße nicht in unserer Hand |
| D: eigenes WASAPI über FFI | volle Kontrolle, kein Subprozess | groß | C-Interop, Geräteverwaltung, Reconnect — neuer Code an der gefährlichsten Stelle |

### 1.5 Vor- und Nachteile

**A** hält die Kette identisch: ein Subprozess, roher PCM-Strom auf stdout, dieselbe
Backpressure, dieselben Tests. Der Preis ist die Geräteauswahl — unter PulseAudio genügt
`'default'`, unter DirectShow braucht es den exakten, lokalisierten Namen. Das ist aber ein
**UI-Thema** (Geräteliste in den Einstellungen), kein Architekturthema.

**C** spart den ffmpeg-Versand für die Aufnahme — aber nicht für Opus und nicht für den
Whisper-Decode (siehe 2.3), der Gewinn verpufft also. Schwerer wiegt: Ein Plugin, das
fertige Dateien liefert, ist mit dem Scratch-Modell unvereinbar; wir bräuchten wieder
Container-Zustand, den Invariante 3 gerade vermeidet.

**D** ist die einzige Option, die den Subprozess wirklich loswird — und die einzige, die
neuen, ungetesteten Code in den Aufnahmepfad legt. Für einen Schulrechner ist das ein
schlechter Tausch.

### 1.6 Empfehlung

**Option A**, umgesetzt als zweite `PcmSource`-Implementierung (`DshowPcmSource`) neben der
bestehenden — nicht als Verzweigung *innerhalb* von `FfmpegPcmSource`. Auswahl in der DI
(`di.dart:77`), nicht im Package.

### 1.7 Begründung

Die Grenze `PcmSource` existiert, ist getestet (`FakePcmSource` fährt Kill-Test und
2-h-Dauerlauf) und trennt genau an der richtigen Stelle: oberhalb Bytes, unterhalb
Betriebssystem. Alles, was die Aufnahme wertvoll macht — Lückenlosigkeit, `fsync`,
Rollover, Recovery — liegt bereits oberhalb dieser Grenze. Eine Verzweigung innerhalb der
Klasse würde diese Trennung wieder aufweichen und den bestehenden, teuer erkauften
Testbestand entwerten.

---

## 2. Modell-Runtimes (whisper.cpp, llama.cpp) und GPU

### 2.1 Problem

Beide Runtimes sind CPU-only-Linux-Builds im Entwickler-Cache. Auf Windows werden andere
Binärdateien gebraucht (`.exe`), und der Zielrechner hat eine NVIDIA-GPU — das verändert
nicht nur den Aufruf, sondern eine **Invariante**.

### 2.2 Anforderungen

1. Dieselbe Aufruf-Schnittstelle für CPU-Linux und GPU-Windows.
2. Die Ausgabe-Garantien bleiben: GBNF-Grammatik (M6b), `--temp 0`, VAD-Modell für Whisper.
3. Invariante 1 (sequenzielles Laden) muss auf beiden Plattformen **nachweisbar** bleiben —
   die heutige Messmethode gibt es unter Windows nicht.
4. Kein „stiller GPU-Modus": Wenn die GPU benutzt wird, muss das sichtbar und abschaltbar sein.

### 2.3 Fundstellen

| Ort | Was daran Linux/CPU ist |
|---|---|
| `apps/desktop/lib/config.dart:30` | `'$cache/whisper.cpp/build/bin/whisper-cli'` — Unix-Build-Layout, **kein `.exe`** |
| `apps/desktop/lib/config.dart:33` | `'$cache/llama.cpp/build/bin/llama-cli'` — dito |
| `apps/desktop/lib/config.dart:31,32,34` | Modellpfade, `/`-verkettet |
| `apps/desktop/lib/config.dart:25` | Cache-Wurzel `$HOME/echonote-spike-cache` |
| `packages/ai_engine/lib/src/llama_runner.dart:56` | **`'-ngl', '0'` fest verdrahtet** — die eine Zeile, die GPU ausschließt |
| `packages/ai_engine/lib/src/llama_runner.dart:57-63` | `-t 8`, `-c 4096`, `--temp 0`, `--grammar-file` |
| `packages/transcription/lib/src/whisper_runner.dart:100-118` | Whisper-Argumente; **keine GPU-Option, weder an noch aus** |
| `packages/transcription/lib/src/whisper_runner.dart:89-98` | dritter ffmpeg-Aufruf: Opus → 16-kHz-WAV (whisper.cpp liest kein Opus) |
| `packages/transcription/lib/src/whisper_runner.dart:30` | `ffmpegPath = 'ffmpeg'` — **wird von der DI nie gesetzt** |
| `packages/model_manager/lib/src/process_memory.dart:26` | `/proc/self/status` (VmRSS/VmHWM) — Linux-only |

**Kann der Windows-Build CUDA nutzen?** Nach den Projekt-Releases beider Runtimes: ja —
llama.cpp und whisper.cpp veröffentlichen Windows-x64-Binärpakete auch in CUDA-Varianten
(zusätzlich zu den CPU-Paketen), plus die passenden CUDA-Runtime-DLLs. **Vor dem Bau zu
prüfen** (Versionsstand, Treiber-/CUDA-Version auf dem Schulrechner, ob die GBNF-Option in
derselben Revision funktioniert — auf Linux ist `-j`/`-jf` in unserer Revision defekt, siehe
CLAUDE.md). Zwei Unterschiede im Verhalten sind schon jetzt absehbar:

- **llama.cpp** braucht `-ngl N` > 0, um Schichten auf die GPU zu legen. Unsere `0` ist
  bewusst gesetzt (FLOOR) und müsste konfigurierbar werden.
- **whisper.cpp** benutzt die GPU in einem CUDA-Build **von selbst**; sie wird über
  `--no-gpu` abgeschaltet. Das heißt: Ein versehentlich ausgeliefertes CUDA-Binary würde
  ohne Codeänderung GPU laufen — für Messungen (FLOOR-Treue) ein echtes Problem.

**Und die Invariante:** Mit GPU verschiebt sich der Engpass von RAM auf **VRAM**. Ein
7B-Q4-Modell (~4,7 GB Gewichte) und Whisper `large-v3-turbo` sind auf einer 8-GB-Karte
ebenfalls nicht koresident — die Regel „sequenziell laden" gilt weiter, nur mit anderer
Zahl und anderer Messgröße. `readMemory()` liefert unter Windows schlicht `null`
(`process_memory.dart:27-28`) — sauber degradiert, aber der **Nachweis** fehlt dann. Ohne
Messung ist Invariante 1 auf Windows eine Behauptung.

### 2.4 Optionen für die Aufruf-Grenze

| Option | Idee | Aufwand | Risiko |
|---|---|---|---|
| **A: `RuntimeProfile` in der Konfiguration** | Ein Wertobjekt liefert Binärpfad, Beschleuniger-Flags und Threads; die Runner bauen ihre Argumente daraus | klein | keins Erkennbares |
| B: Zwei Runner-Implementierungen (CPU/GPU) | `LlamaCudaRunner` neben `LlamaCliRunner` | mittel | doppelte Argumentlisten, die auseinanderlaufen |
| C: Flags in der DI zusammenbauen | Die App kennt die Argumente | klein | Fachwissen wandert aus dem Package in die App |

### 2.5 Vor- und Nachteile

**A** hält genau eine Argumentliste je Runtime und macht den Unterschied zu einem **Wert**.
Das ist zugleich das, was Messungen ehrlich hält: Ein Profil `cpu-floor` erzwingt `-ngl 0`
bzw. `--no-gpu` und ist damit auf jeder Maschine reproduzierbar — auch auf der
4080-Entwicklermaschine, wo man sonst versehentlich GPU-Tempo misst.

**B** verdoppelt genau die Stellen, die schwer zu testen sind (Argumentlisten gegen echte
Binaries). Die beiden Runner unterscheiden sich in zwei Flags, nicht in Logik.

**C** wäre der kürzeste Weg und der schlechteste: Die Kenntnis, dass `--temp 0` und
`--grammar-file` **zusammen** die Halluzinationsgarantie bilden, gehört ins Package, nicht
in die Verdrahtung.

### 2.6 Empfehlung

**Option A.** Ein `RuntimeProfile { binaryPath, ffmpegPath, threads, accelerator }` mit
`accelerator ∈ {cpuOnly, cuda}`; `LlamaOptions`/`WhisperOptions` nehmen es entgegen und
übersetzen es in Flags (`-ngl 0` vs. `-ngl N`, `--no-gpu` vs. nichts). Kein Vorgabewert
`'ffmpeg'` mehr in drei Klassen, sondern **ein** Pfad im Profil.

### 2.7 Begründung

Der Unterschied zwischen den Plattformen ist hier kein Verhaltensunterschied, sondern ein
Konfigurationsunterschied — und Konfiguration gehört an eine Stelle, sonst gilt sie
irgendwann an zweien verschieden. Der heutige Zustand belegt das: `ffmpegPath` existiert
dreimal mit demselben Vorgabewert und wird von der DI **kein einziges Mal** gesetzt; auf
Linux fällt das nicht auf, weil `PATH` es rettet.

---

## 3. OS-Annahmen im Code — vollständige Liste

### 3.1 Problem

Verstreute Annahmen brechen unter Windows nicht gemeinsam, sondern einzeln — und einige
davon leise.

### 3.2 Fundstellen

**a) Speicherorte und Umgebungsvariablen**

| Ort | Annahme | Verhalten unter Windows |
|---|---|---|
| `apps/desktop/lib/config.dart:24` | `env['HOME'] ?? ''` | `HOME` ist üblicherweise **nicht gesetzt** → `home = ''` → Speicherort wird `/EchoNote`, Modellpfade werden `/echonote-spike-cache/…`. Startet, findet nichts. Richtig wäre `USERPROFILE`, besser `APPDATA`/`LOCALAPPDATA` bzw. `path_provider` |
| `apps/desktop/lib/config.dart:25-26` | `$home/echonote-spike-cache`, `$home/EchoNote` | Windows-Konvention ist `%LOCALAPPDATA%\EchoNote` |
| `apps/desktop/lib/config.dart:51,54,63-64,68` | Pfade mit `/` gebaut | funktioniert (Win32 akzeptiert `/`), erzeugt aber **gemischte Trenner**, sobald OS-gelieferte Pfade dazukommen — siehe c) |
| `~/.local/bin/echonote`, `~/.local/share/applications/echonote.desktop` (außerhalb des Repos) | Bash-Skript + XDG-Desktop-Eintrag | ersatzlos Linux; Windows braucht Verknüpfung/Installer |

**b) Prozessaufrufe** — es gibt **keine Shell-Aufrufe** im Produktionscode. Kein `sh -c`,
kein `rm`, kein `del`. Gelöscht wird ausschließlich über `dart:io`
(`packages/export/lib/src/project_eraser.dart:101` `f.deleteSync()`, `:52,99`
`existsSync`) und über SQL-Kaskaden. **Das ist portabel und soll so bleiben.**
Aufrufe externer Programme im Produktionscode, vollständig:

| Ort | Programm |
|---|---|
| `packages/audio_engine/lib/src/pcm_source.dart:39` | `ffmpeg` (Mikrofon) |
| `packages/audio_engine/lib/src/opus_encoder.dart:25` | `ffmpeg` (PCM → Opus) |
| `packages/transcription/lib/src/whisper_runner.dart:89` | `ffmpeg` (Opus → WAV) |
| `packages/transcription/lib/src/whisper_runner.dart:119` | `whisper-cli` |
| `packages/ai_engine/lib/src/llama_runner.dart:52` | `llama-cli` |

Nur in Tests: `chmod` (`apps/desktop/test/m7_export_erase_test.dart:255-256`, stellt einen
schreibgeschützten Ordner her) und `ffprobe`
(`packages/audio_engine/test/endurance_harness.dart`). Der `chmod`-Test hat unter Windows
kein Gegenstück — Schreibschutz wird dort über ACLs gesetzt; der Test müsste plattformweise
übersprungen oder umgeschrieben werden.

**c) Pfad-Zerlegung**

| Ort | Bewertung |
|---|---|
| `packages/audio_engine/lib/src/segment_writer.dart:279` | **Bricht still.** `path.split('/')` auf einem `listSync()`-Pfad; siehe 1.3 |
| `apps/desktop/lib/di.dart:150` | `dir.path.split(Platform.pathSeparator).last` — **korrekt**, so muss es aussehen |
| `packages/audio_engine/lib/src/segment_writer.dart:53-57` | Pfad-**Bau** mit `/` — funktioniert, erzeugt aber die gemischten Trenner, über die `:279` stolpert |

**d) Signale und Prozessende**

`packages/audio_engine/lib/src/pcm_source.dart:57` sendet `SIGTERM`. Dart unterstützt unter
Windows nur `sigterm` und setzt es auf ein hartes Beenden um. Für uns tolerierbar: Der
PCM-Strom wird von **uns** geschrieben, ffmpeg hält keinen Container-Zustand. Es ist aber
der Grund, warum das Scratch-Modell auch auf Windows PCM bleiben muss — ein hart beendeter
Opus-Muxer wäre beschädigt.

**e) SQLite-Bereitstellung**

`apps/desktop/lib/di.dart:40` öffnet `NativeDatabase(File(...))`. Unter Linux lädt drift die
**System**-`libsqlite3`. Unter Windows gibt es keine — ohne `sqlite3_flutter_libs` (oder
eine mitgelieferte `sqlite3.dll`) startet die App nicht. Zusätzlich verlangt das Schema
Fähigkeiten, die nicht jede Bibliothek mitbringt:
`packages/database/lib/echonote_database.dart:293-298` braucht **FTS5**, und der
`trigram`-Tokenizer setzt **SQLite ≥ 3.34** voraus. Die gebündelte Variante erfüllt beides
und hat einen unterschätzten Nebeneffekt: Sie macht das Suchverhalten
**plattformunabhängig** — heute hängt es an der zufälligen System-SQLite-Version.

**f) Speichermessung**

`packages/model_manager/lib/src/process_memory.dart:26` liest `/proc`. Unter Windows
liefert die Funktion `null` (`:27-28`) — die App läuft weiter, aber der Nachweis zu
Invariante 1 fehlt. Windows-Gegenstück wäre `GetProcessMemoryInfo`
(`PeakWorkingSetSize`) über FFI.

**g) Wiedergabe**

`apps/desktop/lib/audio_player.dart` benutzt media_kit (libmpv); `apps/desktop/lib/main.dart:14`
initialisiert es. `apps/desktop/pubspec.yaml:13` hängt **fest** an `media_kit_libs_linux`.
Windows braucht `media_kit_libs_windows_audio` — reine Paketfrage, der Code bleibt.

### 3.3 Optionen für Pfade und Speicherorte

| Option | Idee | Aufwand | Risiko |
|---|---|---|---|
| **A: `package:path` + `path_provider`** | `p.join(...)`, `p.basename(...)`; Speicherort über die Plattform-API | klein | keins |
| B: Alles selbst mit `Platform.pathSeparator` | keine neue Abhängigkeit | klein | genau der Fehler von `:279` wiederholt sich beim nächsten Mal |
| C: Nur die kaputte Stelle reparieren | minimal | minimal | die Ursache (Pfade als Strings zerlegen) bleibt |

### 3.4 Vor- und Nachteile

**A** löst Bau *und* Zerlegung mit einer Bibliothek, die gemischte Trenner kennt.
`p.basename()` an `segment_writer.dart:279` wäre die ganze Reparatur. `path_provider` gibt
zudem den Ort zurück, den Windows-Nutzer erwarten — `%LOCALAPPDATA%` statt eines
`~`-Nachbaus. **B** und **C** sparen nichts Nennenswertes und lassen die Fehlerquelle stehen.

### 3.5 Empfehlung

`package:path` im `audio_engine` und in `config.dart` verwenden; den Speicherort hinter
**eine** Funktion legen (heute `EchoNoteConfig.fromEnvironment`, `config.dart:22`), die auf
Linux `$HOME/EchoNote` und auf Windows `%LOCALAPPDATA%\EchoNote` liefert — mit
`ECHONOTE_STORAGE_DIR` als Vorrang, wie heute. **`segment_writer.dart:279` ist unabhängig
davon reparaturwürdig**, weil `p.basename()` auch auf Linux korrekter ist.

### 3.6 Begründung

Von allen gefundenen Stellen ist `:279` die einzige, die **still** falsch liegt statt laut
zu scheitern — und sie sitzt in der Wiederherstellung nach einem Absturz, also im
Notfallpfad, den man am seltensten übt. Solche Stellen sind teurer als fehlende Features.
`HOME` dagegen scheitert sofort und sichtbar; das ist Einrichtung, kein Risiko.

---

## 4. Flutter auf Windows

### 4.1 Problem

Der Flutter-Anteil gilt als trivial portierbar. Zu klären ist, was davon stimmt und wo die
harten nativen Brocken liegen.

### 4.2 Fundstellen und Befund

- **Es gibt kein Windows-Target.** `apps/desktop/` enthält nur `linux/`. Ein
  `flutter create --platforms=windows .` legt es an; der Dart-Code selbst braucht dafür
  keine Änderung.
- **`media_kit_libs_linux`** (`apps/desktop/pubspec.yaml:13`) ist die einzige explizit
  linux-gebundene Abhängigkeit. Ersatz: `media_kit_libs_windows_audio`.
- **SQLite** fehlt als Abhängigkeit für Windows (siehe 3.2e).
- **Integrationstests** laufen mit `-d linux` (elf Aufrufe in `CLAUDE.md` und den
  Testköpfen); unter Windows `-d windows`. Die Tests selbst sind portabel, mit **einer**
  Ausnahme: der `chmod`-Test (3.2b).
- **Auslieferung**: Bash-Startskript und `.desktop`-Eintrag sind Linux-Artefakte außerhalb
  des Repos; Windows braucht Verknüpfung oder Installer (MSIX/Inno Setup) — und muss die
  Modelle (~9,5 GB) und ffmpeg irgendwo unterbringen, was heute der Entwickler-Cache tut.

Die harten Brocken sind damit **keine Flutter-Brocken**: Mikrofon-Eingang (1), Runtimes und
GPU (2), SQLite-Bereitstellung (3.2e), Auslieferung der großen Artefakte.

### 4.3 Optionen für den Zeitpunkt

| Option | Idee | Aufwand jetzt | Risiko |
|---|---|---|---|
| **A: Grenzen jetzt, Windows-Target später** | Nur Abstraktionen einziehen, kein `windows/`-Ordner | klein | Annahmen bleiben unbewiesen, bis jemand baut |
| B: Windows-Target jetzt anlegen und leer mitschleppen | CI könnte kompilieren | mittel | zweite Plattform ohne Nutzer pflegt sich nicht von selbst |
| C: Nichts tun, später portieren | null | die Streuung wächst weiter (heute: drei `ffmpeg`-Vorgaben, morgen fünf) |

### 4.4 Vor- und Nachteile

**A** kostet wenig und wirkt sofort auch unter Linux (ein Pfad statt drei, ein
Speicherort-Entscheid statt einem verstreuten). **B** erzeugt Pflegeaufwand für etwas, das
niemand benutzt, und beweist ohne Runtimes und Mikrofon-Backend ohnehin nur, dass Dart
kompiliert. **C** ist die teuerste Variante, weil jede weitere Linux-Funktion neue
Fundstellen anlegt.

### 4.5 Empfehlung

**Option A.** Keine Windows-Dateien, keine zweite Plattform in der CI — aber die vier
Grenzen aus dem nächsten Abschnitt beim Weiterbauen einhalten.

### 4.6 Begründung

Die Portierung scheitert nicht an Flutter, sondern an vier nativen Anbindungen. Deren
Kapselung ist **auch ohne Windows** die sauberere Struktur; sie zahlt sich also unabhängig
davon aus, ob die Windows-Version je gebaut wird. Ein leeres Windows-Target dagegen zahlt
sich erst dann aus und kostet vorher.

---

## Kapselungs-Empfehlungen

Was beim Weiterbauen an Linux **jetzt** eingezogen werden sollte, nach Nutzen sortiert.
Alle vier sind klein; keiner erfordert Windows-Wissen.

### E1 — Ein Ort für externe Programme und Modelle (wichtigste)

Heute: `ffmpegPath = 'ffmpeg'` dreimal unabhängig
(`pcm_source.dart:31`, `opus_encoder.dart:15`, `whisper_runner.dart:30`), von der DI nie
gesetzt; Binärpfade in `config.dart:30-34` von Hand verkettet, ohne `.exe`, ohne
Beschleuniger-Begriff.

Vorschlag: `RuntimeProfile` (Wertobjekt in `common` oder `domain`) mit `ffmpegPath`,
`whisperBinary`, `llamaBinary`, `threads`, `accelerator`. `EchoNoteConfig` erzeugt es, die
DI reicht es durch, die Runner lesen daraus. **Nutzen auf Linux sofort:** ein mitgeliefertes
ffmpeg oder ein anderer Build ist dann eine Zeile, keine Suche.

### E2 — Pfade nie als Strings zerlegen

`p.basename()`/`p.join()` statt `split('/')`. Die eine kaputte Stelle ist
`segment_writer.dart:279`; die Regel ist wichtiger als die Stelle. `di.dart:150` zeigt, wie
es aussehen soll.

### E3 — Der Speicherort kommt aus einer Funktion, nicht aus `HOME`

`config.dart:22-36` bleibt der einzige Ort, der entscheidet, wo Daten liegen. Heute
`$HOME/EchoNote`; die Funktion darf das später plattformweise beantworten, ohne dass ein
Aufrufer davon erfährt. Kein zweiter Ort im Code darf `HOME` lesen.

### E4 — Der Beschleuniger ist ein Wert, kein fester Flag

`llama_runner.dart:56` (`-ngl 0`) und die whisper.cpp-Argumente
(`whisper_runner.dart:100-118`) leiten ihre Flags aus `RuntimeProfile.accelerator` ab.
**Auch für Linux relevant:** Ein Profil `cpu-floor` macht FLOOR-treue Messungen auf der
4080-Maschine reproduzierbar, statt sie an einen CPU-only-Build zu binden.

### Ausdrücklich **nicht** kapseln

- **Das Schreibmodell.** `SegmentWriter` ist bereits OS-frei; jede weitere Schicht davor
  würde die Crash-Sicherheit nur verschleiern.
- **Löschen.** Läuft über `dart:io` und SQL-Kaskaden, ohne Shell — portabel wie es ist.
- **`readMemory()`.** Gibt außerhalb von Linux `null` zurück und degradiert damit sauber.
  Ein Windows-Gegenstück wird **erst** gebraucht, wenn dort gemessen werden soll.
- **`PcmSource` / `OpusEncoder` / `WhisperRunner` / `LlamaRunner`.** Die Grenzen existieren
  bereits und sitzen richtig. Windows fügt Implementierungen hinzu, es ändert keine Verträge.

## Was diese Sondierung nicht geklärt hat

- Ob die Windows-CUDA-Builds beider Runtimes **die GBNF-Option** in derselben Revision
  korrekt unterstützen (auf Linux ist `-j`/`-jf` in unserer Revision defekt).
- Ob ffmpeg einen brauchbaren WASAPI-**Input** hat, oder ob `dshow` der einzige Weg bleibt.
- Wie sich `fsync` im Sekundentakt unter Windows mit aktivem Defender verhält
  (Durchsatz/Latenz) — der 2-h-Dauerlauf müsste dort wiederholt werden.
- Wie die ~9,5 GB Modelle auf einem Schulrechner ausgeliefert und aktualisiert werden.
  Das ist ein Auslieferungs-, kein Portierungsthema — aber es entscheidet mit darüber, ob
  die Windows-Version je benutzt wird.
