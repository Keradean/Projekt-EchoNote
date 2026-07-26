# 11 — KI-Pipeline (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Pipeline (v1)
```
Audio → Preprocessing (VAD) → Transkription → Confidence-Analyse/Markierung → Zusammenfassung
```
Jede Stufe ist ein Use-Case, ruft die native `AiEngine` und schreibt Zwischenergebnisse
persistent (wiederaufnehmbar). **Kein** Knowledge-Extraction-/RAG-/OCR-Zweig in v1.

## Anti-Halluzinations-Regeln (oberste Priorität, in `domain` als Policy)
1. **Nur belegbare Ausgaben.** Die Zusammenfassung beruht ausschließlich auf tatsächlichem
   Transkript. Externes Wissen ist verboten.
2. **Markieren statt raten.** Unsichere Stellen → `[Unklare Passage HH:MM:SS]`, nie
   Vermutung. In Spike A hat das 7B-Modell den vagen Termin korrekt als „wird nachgereicht"
   belassen; das 3B **erfand** einen bestätigten Termin → 3B ausgeschlossen.
3. **VAD-Gating unmittelbar vor der Transkription** — verhindert Whisper-Erfindungen auf
   Stille/Rauschen. **Ausdrücklich nicht bei der Aufnahme** (präzisiert in M2): Die
   Aufnahme bleibt lückenlos, sonst verschöbe sich die Zeitachse und `audio_ref`, der
   Sprung zur Originalstelle sowie das Source-Grounding der Zusammenfassung (M6) würden
   ungenau. Das VAD arbeitet daher auf dem fertigen Segment als Filter für den
   Whisper-Aufruf, nicht als Filter für das gespeicherte Audio.
4. **Wiederholungs-/`no_speech`-Behandlung in der ASR** — Spike B zeigte beim `small`-Modell
   eine Wiederholungsschleife; v1 nutzt `no_speech`-/Logprob-Schwellen und
   Repetition-Detection, um solche Schleifen zu unterdrücken/markieren.
5. **Faithful-Summary-Setup + erzwungenes Grounding (v1):** strenger System-Prompt +
   `temp 0` (Spike A: reicht für Treue), **zusätzlich in v1 erzwungen** (Backlog M6):
   Source-Grounding (jede Aussage mit Transkript-Beleg/Zeitstempel) + `[Unklare Passage]`
   als Pflicht-Ausgabeverhalten. Eine schwerere separate Verifikations-/Zitier-Schicht
   bleibt v2.

## Confidence in v1
Aus den whisper.cpp-Logprobs abgeleitete Satz-Confidence steuert die Markierung:

| Confidence | v1-Verhalten |
|------------|--------------|
| über Schwelle | normaler Satz |
| unter Schwelle | `is_uncertain = true` → `[Unklare Passage HH:MM:SS]` |

> Die feineren Stufen (≥95 % automatischer Vorschlag / 80–95 % bestätigen / <80 % nur
> markieren) gehören zu **v2-Features** (Kalender-/Task-Vorschläge). v1 nutzt eine einzelne
> Unsicherheitsschwelle; der genaue Wert wird an echten Transkripten kalibriert.

## Modell-Rollen (v1)
| Aufgabe | Modell | Runtime | Anmerkung |
|---------|--------|---------|-----------|
| ASR | whisper `large-v3-turbo` | whisper.cpp, CPU | Word-/Segment-Timestamps + Confidence |
| Zusammenfassung | Qwen2.5-7B-Q4 | llama.cpp, CPU | eine Stufe, `temp 0`, strenger Prompt |

**Kein** Embedding-/VAD-Modell-Zoo in v1 über das Nötige hinaus: VAD als leichtgewichtiger
Schritt (z. B. Silero via ONNX oder whisper.cpp-internes VAD) genügt.

## Zusammenfassung (eine Stufe)
- Eingabe: das (bei Bedarf gekürzte/gefensterte) Transkript eines Projekts.
- Ausgabe: `summary.md`, strikt transkriptbasiert, Unsicherheit erhalten.
- Läuft **nach** vollständiger Transkription (sequenzielles Laden, Kap. 09).
- Mehrstufige Zusammenfassung (Kurz/Mittel/…/Prüfung) ist **v2**.

## Was v1 NICHT tut
Keine Kalender-/Task-Erkennung, keine Knowledge Extraction, kein RAG-Chat, keine
Formel-/OCR-Verarbeitung. Diese bauen auf dem v1-Fundament auf und folgen in v2 (siehe
`00-MVP-SCOPE.md`).
