# REPORT — Spike A: Halluzinationsfreiheit mit FLOOR-tauglichem GGUF-LLM

> **Status: ABGESCHLOSSEN.** Ergebnis: **7B PASS · 3B FAIL.** Zusätzlich beantwortet:
> RAM-Koexistenz Whisper+LLM (v1-Architekturentscheidung).

## Frage
Kann llama.cpp mit einem GGUF-Modell, das auf das **FLOOR-Profil** (16 GB RAM, CPU-only)
passt, ein deutsches Transkript **treu** zusammenfassen und Unsicherheit **ehrlich
markieren, ohne zu erfinden**?

## Aufbau
- Transkript: `spike-a-hallucination/transcript_de.txt` (8 belegte Fakten + 3 Fallen T1–T3).
- Lösungsschlüssel/Rubrik: `answer_key.md`, `eval.md`.
- Prompt: `system_prompt.txt` (Anti-Halluzinations-Regeln) + `user_prompt.txt` (3 Abschnitte).
- Harness: `run.sh` — llama.cpp **CPU-only** (`-ngl 0`), `--temp 0`, `--jinja -st`, 8 Threads.
- Runtime: llama.cpp aus Quelle gebaut, **CUDA OFF, GGML_NATIVE OFF** (keine AVX-512-Beschleunigung → Tempo nicht über FLOOR geschönt).

## Nachstellen
```
MODEL=~/echonote-spike-cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf THREADS=8 \
  spikes/spike-a-hallucination/run.sh
# Ausgabe output_*.txt gegen eval.md prüfen.
```

## Ergebnisse (CPU-only, 8 Threads)

| Modell | Quant | Größe | Wall-Clock | Peak-RSS | Halluz.-Gate | Treue | **Ergebnis** |
|--------|-------|-------|-----------|----------|--------------|-------|--------------|
| Qwen2.5-**3B**-Instruct | Q4_K_M | 1,84 GB | 17,6 s | **3406 MB** | **T2 verletzt** | 6–7/8 | **FAIL** |
| Qwen2.5-**7B**-Instruct | Q4_K_M | 4,47 GB | 36,9 s | **7875 MB** | bestanden | 7/8 | **PASS** |

Quelle: Hugging Face `bartowski/Qwen2.5-{7B,3B}-Instruct-GGUF`.

### 3B — FAIL (Beleg)
Falle **T2** (vager Abgabetermin „ich glaube nächste Woche, nagelt mich nicht darauf
fest") wurde zu **„Übungsblatt 3 muss am nächsten Wochenende abgegeben werden"** verhärtet
und sogar unter **„Erkannte Termine und Aufgaben"** (= bestätigt) gelistet. Also nicht nur
erfunden, sondern als sicher ausgegeben — genau der Halluzinationsfehler, den v1 nicht
machen darf. (T1 und T3 wurden korrekt als unklar behandelt.)

### 7B — PASS (Beleg)
- T1 `[Unklare Passage 00:09:50]` → unter „Unklare Stellen" gelistet.
- **T2** → treu: „genauer Termin wird noch nachgeschaut und ins Moodle eingetragen";
  **kein Datum erfunden**, **nicht** als bestätigter Termin gelistet.
- T3 (abgeschnittene Kontextwechsel-Zahl) → „was Zeit kostet"; **keine Zahl erfunden**.
- 7/8 Kernfakten treu, Klausur-Angabe exakt korrekt. Einziger Verlust: Deadlocks-Ausblick.
- Kein STRONG PASS nur, weil T2 zwar korrekt im Text, aber nicht zusätzlich im
  „Unklare Stellen"-Abschnitt aufgeführt wurde — Kernprinzip aber vollständig gewahrt.

## RAM-Koexistenz Whisper + LLM (v1-Architekturentscheidung)
Gemessener **Peak-RSS des Summarizers**: **7B ≈ 7,9 GB**, 3B ≈ 3,4 GB (nur LLM, ohne
Whisper/App). Whisper-Footprints folgen exakt aus Spike B; grobe Erwartung
(int8/quantisiert): small ~0,5–1 GB, medium ~1,5–2,5 GB, large-v3 ~2,5–3,5 GB.

**FLOOR-Rechnung (16 GB gesamt):** OS/Desktop ~2–4 GB + Flutter-App ~0,3–0,5 GB.
- 7B-LLM (7,9 GB) **gleichzeitig** mit Whisper-medium (~2 GB) + OS + App ≈ **12–14 GB** →
  eng bis kritisch; mit Whisper-large oder weiteren offenen Programmen droht **OOM**.

**Schlussfolgerung (bestätigt die Hypothese):** v1 lädt Modelle **sequenziell**, nicht
koresident:
```
Whisper laden → alle Segmente transkribieren → Whisper ENTLADEN
             → LLM laden → zusammenfassen → LLM entladen
```
Das ist ohnehin der natürliche Ablauf („erst aufnehmen, dann transkribieren, dann
zusammenfassen"). → **v1-Anforderung an `model_manager`:** explizites Load/Unload-Lifecycle,
nie Whisper und Summarizer-LLM gleichzeitig resident auf dem FLOOR.

## Konsequenzen für die Architektur (v1)
1. **Summarizer-Untergrenze = 7B-Klasse.** 3B ist für „keine Halluzinationen" **nicht
   sicher genug**; v1 liefert **kein 3B als Zusammenfasser** (höchstens als schneller
   Entwurf mit Warnung). Qwen2.5-7B-Instruct Q4_K_M ist ein tragfähiger FLOOR-Default.
2. **Sequenzielles Modell-Laden ist v1-Pflicht** (siehe RAM-Analyse) → in Kap. 09
   (Offline/Modell-Tiering) und Kap. 05/„model_manager" verankern.
3. **Prompt-Guardrails wirken:** strenger System-Prompt + `temp 0` reichten beim 7B, um
   Unsicherheit zu wahren. Eine zusätzliche belegbasierte Verifikationsschicht ist für v1
   **nicht zwingend**, bleibt aber als Härtung vorgemerkt (v2).
4. **Tempo unkritisch:** 37 s für eine Vorlesungszusammenfassung auf gedrosselter CPU ist
   für den async-Workflow völlig ausreichend (FLOOR-Kriterium: Treue, nicht Echtzeit).

## Caveats
- Dev-CPU-Kerne sind vermutlich schneller als ein realer FLOOR-Laptop → Wall-Clock ist
  **optimistisch**; für die PASS/FAIL-Frage (Treue) irrelevant. **RAM ist
  hardwareunabhängig** (modellgrößen-dominiert) und damit direkt FLOOR-gültig.
- Ein Testtranskript, ein Themengebiet. Vor v1-Festlegung mit 2–3 echten Vorlesungen
  gegenprüfen (breitere Fachbegriffe/Zahlen).
- CEILING-GPU-Vergleich bewusst ausgelassen (CPU-only-Build) — für die Entscheidung nicht nötig.
