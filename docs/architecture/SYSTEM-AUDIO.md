# System-Audio aufnehmen (Calls, Meetings) — Befund (01.08.2026)

> **Status: geprüft und gemessen, nichts gebaut.** Anlass ist die Vision „Calls und
> Meetings aufnehmen": Ein reines Mikrofon nimmt die Gegenseite nicht auf.

## 1. Was EchoNote heute aufnimmt: **nur das Mikrofon**

`packages/audio_engine/lib/src/pcm_source.dart:41` startet ffmpeg mit

```
-f pulse -i default
```

und `device` ist mit `'default'` vorbelegt (`:31`). Alle Aufrufstellen benutzen die
Vorgabe (`apps/desktop/lib/di.dart:77`, dazu ein Integrationstest) — es gibt **keine**
Stelle, die etwas anderes wählt.

`default` löst PulseAudio/PipeWire zur **Default Source** auf. Auf dieser Maschine:
`alsa_input.pci-0000_00_1f.3.pro-input-0` — das Mikrofon. Damit steht fest:

**Von einem Discord- oder Meeting-Call landet heute ausschließlich die eigene Stimme im
Transkript. Alle anderen Teilnehmer fehlen vollständig.**

## 2. Trägt der Loopback-Weg? **Ja, gemessen**

Gemessen mit je 3 s Aufnahme (16 kHz mono s16le ⇒ ~96 000 Bytes) bei gleichzeitig
abgespieltem Testton:

| Lauf | Quelle | Bytes | mean_volume | max_volume |
|---|---|---|---|---|
| **A2** | `@DEFAULT_MONITOR@` (System-Ton) | 96 332 | **−21,5 dB** | −2,5 dB |
| **B2** | Mikro + Monitor, `amix` + Pegelausgleich | 97 696 | **−20,8 dB** | −4,9 dB |
| B3 | Mikro + Monitor, `amix` **ohne** Ausgleich | — | −28,5 dB | — |
| C | nur Mikro, kein Ton (Vergleichsmaßstab) | 96 948 | −60,8 dB | −52,2 dB |

Gegen die −61 dB Raumstille sind −21 dB unmissverständlich echtes Signal. **Der
Loopback-Weg funktioniert, und Mischen von Mikro + System-Ton in einem einzigen
ffmpeg-Prozess funktioniert auch.** Byteanzahl und Taktung stimmen; das Format ist
dasselbe, das die Aufnahme-Engine ohnehin erwartet.

### Der erste Versuch schlug fehl — und das ist selbst ein Befund

Der erste Anlauf nahm den **fest benannten** Monitor
`alsa_output.pci-0000_00_1f.3.pro-output-0.monitor` und lieferte −91 dB, also digitale
Stille. Grund: Zwischen der Geräteauflistung und dem Test hatte sich der **Standard-Sink
geändert** (Bluetooth-Kopfhörer verbunden, `bluez_output.…`). Aufgenommen wurde also der
Monitor eines Geräts, das nichts abspielte.

Das ist kein Testfehler, den man wegräumt, sondern die Fallstricke-Frage in ihrer
schärfsten Form: **Ein fest verdrahteter Gerätename ist nicht nur maschinenspezifisch, er
ist nicht einmal sitzungsstabil.**

## 3. Wie es gekapselt gehörte

Die Grenze existiert bereits und sitzt richtig: `PcmSource`
(`packages/audio_engine/lib/src/pcm_source.dart:24`) liefert einen Strom von
`Uint8List`-Blöcken, sonst nichts. Alles, was EchoNote an der Aufnahme wertvoll macht —
Lückenlosigkeit, `fsync` im Sekundentakt, Segment-Rollover, Wiederherstellung nach
Absturz — liegt **oberhalb** dieser Grenze und weiß nichts von Geräten.

Vorschlag, ohne dass hier etwas gebaut wäre:

- **Eine zusätzliche Implementierung**, nicht ein Schalter in der bestehenden:
  `FfmpegPcmSource` bleibt „ein Eingang", daneben eine `MixedPcmSource` mit zwei
  Eingängen und `amix`. Gleiche Klasse mit `if` würde die Grenze aufweichen, an der die
  Windows-Portierung später ansetzt.
- **Was aufgenommen wird, ist ein Wert**, kein Sonderfall — dieselbe Haltung wie beim
  `RuntimeProfile` der GPU-Wahl: `AudioQuelle { mikrofon, systemton, beides }`. Die
  Oberfläche wählt, die Engine bekommt eine `PcmSource`.
- **Geräteauflistung gehört hinter ein Interface**, nicht in die Engine: Wer die Liste
  der Quellen holt, ist plattformabhängig (`pactl` unter Linux, WASAPI-Enumeration unter
  Windows). Der Vertrag wäre `List<AudioGeraet> verfuegbar()` — die Engine sieht nur
  Namen und IDs.

### Windows bricht hier, wenn man nicht aufpasst

Der Linux-Weg beruht darauf, dass PulseAudio/PipeWire **zu jedem Ausgang einen
Monitor-Eingang** anbietet. Das gibt es unter Windows so nicht:

- WASAPI kennt **Loopback-Capture**, aber das ist eine native API — kein ffmpeg-Eingang.
- ffmpegs Windows-Eingang ist `-f dshow`; ein allgemeines Loopback ist darüber
  **nicht** verfügbar. „Stereo Mix" existiert nur, wenn der Treiber es anbietet, und ist
  auf moderner Hardware meist abgeschaltet oder gar nicht vorhanden. *(Vor dem Bau zu
  prüfen — ffmpeg-Versionsstand.)*
- Bleibt: eine native WASAPI-Loopback-Anbindung (FFI) oder ein virtuelles Audiokabel,
  das der Nutzer installieren müsste — Letzteres widerspricht „nichts installieren
  müssen".

**Folge:** System-Audio ist die erste Funktion des Projekts, die auf Windows eine
**eigene Implementierung** braucht statt nur ein anderes Binary. Genau deshalb muss sie
hinter `PcmSource` bleiben: Dann ist es eine Klasse mehr, kein Umbau.

## 4. Fallstricke, die vor dem Bau geklärt sein müssen

**a) Gerätewahl — nicht verdrahten, sondern auflösen.** Empirisch belegt (siehe oben):
Feste Namen sind wertlos. Die symbolischen Namen **`@DEFAULT_MONITOR@`** und
**`@DEFAULT_SOURCE@`** funktionieren nachweislich und lösen serverseitig beim
Verbindungsaufbau auf. Sie sind die richtige Voreinstellung.

**b) Der Standard kann sich mitten in der Aufnahme ändern.** Genau das ist mir während
dieser Sitzung passiert. Ein Stream, der auf `@DEFAULT_MONITOR@` gestartet wurde, bleibt
am *damals* aufgelösten Gerät hängen. Verbinden sich mitten in einer Besprechung
Kopfhörer, nimmt EchoNote ab da **Stille** auf — ohne Fehlermeldung. Das ist derselbe
Fehlertyp wie im VAD-Befund: nichts stürzt ab, es fehlt nur alles. Nötig wäre mindestens
eine Pegelüberwachung, die Dauerstille meldet.

**c) `amix` dämpft — und das trifft ausgerechnet das VAD.** Ohne Ausgleich mischt ffmpeg
jeden Eingang mit halber Amplitude: gemessen **−28,5 dB statt −20,8 dB**, also rund 6–8 dB
Verlust. Der VAD-Befund (`BEFUND-transkript-anzeige.md`) hält fest: −47,3 dB kam durch,
−56,5 dB wurde weggefiltert. Ein leiser Sprecher, der heute knapp durchkommt, fiele nach
dem Mischen **unter die Schwelle**. Ein Pegelausgleich (`volume=2` o. ä.) ist deshalb
nicht Kosmetik, sondern Voraussetzung.

**d) Zwei Quellen, zwei Uhren.** Mikrofon und Monitor sind unabhängig getaktete Streams.
Über 3 s ist das folgenlos; über zwei Stunden kann Drift auflaufen und die Zeitachse
verschieben — und die Zeitachse ist in diesem Projekt die Grundlage von `audio_ref`,
Klick-Sprung und Beleg. **Ungemessen.** Der 2-h-Dauerlauf (`endurance_harness.dart`) ist
das vorhandene Werkzeug dafür; ffmpeg-seitig wäre `aresample=async=1` der Hebel.

**e) Rechtliches, kurz und ohne Belehrung.** System-Audio nimmt die **anderen**
Teilnehmer auf. In Deutschland ist das Aufzeichnen des nichtöffentlich gesprochenen
Wortes ohne Einverständnis strafbewehrt (§ 201 StGB). Für den Eigengebrauch an
Vorlesungen ist die Lage anders als in einem Vieraugengespräch. Technisch folgt daraus
nichts Zwingendes, aber es spricht dafür, den Aufnahmeindikator bei System-Audio
**deutlicher** zu machen als beim Mikrofon — und es ist ein Grund, diese Funktion bewusst
ein- statt auszuschalten.

## 5. Aufwand und Empfehlung

| Schritt | Umfang |
|---|---|
| `MixedPcmSource` (zwei Eingänge + `amix` + Pegelausgleich) | **klein** — der Aufruf steht oben, gemessen funktionsfähig |
| Quellenwahl als Wert + Auswahl in der Aufnahmeseite | klein |
| Geräteauflistung hinter einem Interface (Linux: `pactl`) | klein–mittel |
| Pegelüberwachung „seit N Sekunden Stille" | klein, aber nötig (Fallstrick b) |
| Drift über 2 h messen | mittel — Dauerlauf, vorhandenes Werkzeug |
| **Windows-Implementierung (WASAPI-Loopback)** | **groß** — eigene native Anbindung |

**Empfehlung:** Wenn Call-Aufnahme gebaut wird, dann als **eigene `PcmSource` neben der
bestehenden**, mit `@DEFAULT_SOURCE@`/`@DEFAULT_MONITOR@` als Voreinstellung, Pegelausgleich
und Stille-Überwachung. Der Linux-Teil ist überschaubar; der Drift-Nachweis über zwei
Stunden ist die eigentliche Abnahme, nicht das Mischen selbst.

**Nicht empfohlen** ist, das in die bestehende `FfmpegPcmSource` hineinzuschalten: Die
Windows-Variante wird eine andere Mechanik haben, und dann steht der Schalter im Weg.
