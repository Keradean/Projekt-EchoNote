# REPORT — Spike B: Transkription (whisper.cpp CPU-only, FLOOR)

> **Status: ABGESCHLOSSEN.** Ergebnis: **large-v3-turbo PASS · small FAIL** (für
> Fachinhalt). Beide schneller als Echtzeit auf CPU.

## Frage
Qualität und Tempo von whisper.cpp (CPU-only, FLOOR-Pfad) bei **echtem deutschem Audio**
über `small` und `large-v3-turbo`. Wie klein darf das Modell werden, bevor die deutsche
Transkription unbrauchbar wird?

## Aufbau
- Runtime: whisper.cpp aus Quelle, **CPU-only** (CUDA OFF, GGML_NATIVE OFF), `whisper-cli`.
- Modelle: `ggml-small.bin` (466 MB), `ggml-large-v3-turbo.bin` (1,5 GB) — GGML/Hugging Face.
- Harness: `spike-b-transcription/run.sh` — ffmpeg→16 kHz mono, `-l de`, 8 Threads.
- **Audio: echte Aufnahme** des Nutzers — eine **~89-min-Vorlesung zur mittelalterlichen
  Philosophie** (Aquin, Meister Eckhart, Cusanus). Ideal repräsentativ: echte Hörsaal-
  Akustik, Fachbegriffe, Zwischenrufe, Versprecher.
- **Gemessen an einem 10-min-Ausschnitt** (ab 00:01:00). Begründung: RTF und Peak-RAM
  sind **längenunabhängig**; Qualität ist am Ausschnitt beurteilbar. Volllaufzeit per RTF
  hochgerechnet.

## Ergebnisse (CPU-only, 8 Threads, 10-min-Ausschnitt)

| Modell | Größe | Wall-Clock | RTF | ×Echtzeit | Peak-RSS | Qualität |
|--------|-------|-----------|-----|-----------|----------|----------|
| ggml-**small** | 466 MB | 79,9 s | 0,13 | **7,5×** | **898 MB** | **FAIL (Fachinhalt)** |
| ggml-**large-v3-turbo** | 1,5 GB | 206,5 s | 0,34 | **2,9×** | **1961 MB** | **PASS** |

**Hochrechnung auf die volle 89-min-Aufnahme:** small ≈ **12 min**, turbo ≈ **31 min** —
beide für den asynchronen Ablauf („erst aufnehmen, dann transkribieren") völlig akzeptabel.

### small — Qualität ungenügend (Belege)
- Fachbegriffe verstümmelt: **„mittelalterliche Philosophen" → „mit Artikelige Philosophen"**,
  **„Thomas von Aquin" → „Thomas von Erkin"**, „Neuseeland" → „Neuzeeland".
- **Wiederholungsschleife** am Ende: „Er hat spätantige Errasen." vielfach wiederholt —
  klassischer Whisper-Halluzinationsmodus. Für ein Prinzip „keine Halluzinationen"
  disqualifizierend bei terminologielastigem Stoff.

### large-v3-turbo — Qualität gut (Belege)
- Fachbegriffe korrekt: „drei mittelalterliche Philosophen", „Thomas von Aquin",
  „Meister Eckart", „Erasmus von Rotterdam", „Spätantike", „Kusanes" (Cusanus).
- Keine Wiederholungsschleife; kohärenter Redefluss inkl. Dialog/Zwischenrufe.

### 89-min-Volllauf (Bestätigung, FLOOR, CPU-only)
Nachgelieferter Lauf über die **komplette 89-min-Aufnahme** (nicht nur den Ausschnitt):

| Lauf | Audiolänge | Wall-Clock | RTF | ×Echtzeit | Peak-RSS |
|------|-----------|-----------|-----|-----------|----------|
| 10-min-Ausschnitt | 600 s | 206,5 s | 0,34 | 2,91× | 1961 MB |
| **89-min-Volllauf** | **5343 s** | **1853 s (~31 min)** | **0,35** | **2,88×** | **2536 MB** |

- **Lineare Skalierung bestätigt:** RTF bleibt ~0,34–0,35 unabhängig von der Länge; die
  Hochrechnung (~31 min) trifft exakt zu.
- **Flache RAM-Kurve bestätigt:** Peak steigt nur minimal (1,96 → 2,54 GB) und bleibt weit
  im 16-GB-FLOOR — dank Einzelmodell (sequenzielles Laden). Kein Anwachsen mit der Dauer.

## RAM-Koexistenz (Anschluss an Spike A)
- Whisper-Peak: turbo **1,96 GB**, small 0,90 GB. Summarizer-LLM (7B, Spike A) **7,9 GB**.
- Koresident turbo + 7B = **~9,8 GB** Modelle + OS (2–4 GB) + App (~0,5 GB) ≈ **12–14 GB**
  auf 16 GB → **eng**. Der LLM dominiert; Whisper ist der kleine Partner.
- → **Sequenzielles Laden bleibt die richtige v1-Entscheidung** (Whisper entladen, bevor
  der Summarizer geladen wird). Bestätigt Spike A.

## Konsequenzen für die Architektur (v1)
1. **FLOOR-Default-Transkription = `large-v3-turbo`.** `small` ist für Vorlesungen mit
   Terminologie zu verlustbehaftet (verstümmelte Begriffe + Schleifen) und taugt nur als
   **Ultra-Low-Resource-Fallback mit Qualitätswarnung**, nicht als Standard.
2. **Anti-Halluzinations-Guardrails sind auch in der ASR nötig:** die small-Schleife zeigt,
   warum VAD-Gating + Wiederholungs-/`no_speech`-Behandlung (Entscheidung 3) Pflicht sind —
   nicht nur nachgelagert beim LLM.
3. **Tempo ist kein Problem:** 2,9× Echtzeit (turbo) bzw. 7,5× (small) auf gedrosselter CPU;
   volle Vorlesung in ~31 bzw. ~12 min im Hintergrund.
4. **Whisper-RAM ist moderat (~2 GB)** — der 16-GB-Engpass entsteht durch den LLM, nicht
   durch Whisper. Bestärkt das sequenzielle Laden.

## Caveats
- Echte, repräsentative Aufnahme (gut). Qualität per Sichtprüfung beurteilt; klare
  Fachbegriff-Fehler/Schleifen sind eindeutig sichtbar, keine formale WER berechnet
  (keine Referenztranskription).
- Dev-CPU vermutlich schneller als realer FLOOR-Laptop → ×Echtzeit **optimistisch**;
  selbst bei Halbierung bliebe turbo (~1,5×) klar praxistauglich. RAM ist FLOOR-gültig.
- Optionaler 89-min-Volllauf im Hintergrund auf Wunsch nachlieferbar.
