# 12 — Qualitätskontrolle (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Zweck
Unsicherheit **sichtbar** machen, bevor daraus eine Zusammenfassung entsteht — die
praktische Umsetzung des Prinzips „keine Halluzinationen". v1 hält das bewusst schlank.

## Position in der Pipeline
```
Transkription → Confidence-Analyse + ASR-Guardrails → Markierung → (erst dann) Zusammenfassung
```

## v1-Grundset an Markierungen
| Signal | Quelle | Reaktion |
|--------|--------|----------|
| Geringe Confidence | whisper.cpp-Logprobs < Schwelle | Satz `is_uncertain` → `[Unklare Passage HH:MM:SS]` |
| `no_speech` / Stille | VAD + `no_speech`-Schwelle | Segment/Passage nicht als Text ausgeben |
| **Wiederholungsschleife** | Repetition-Detection (n-gram) | Schleife abschneiden + Stelle als unsicher markieren |

> Die Wiederholungs-Erkennung ist v1-Pflicht wegen des in **Spike B** beobachteten
> `small`-Schleifenfehlers („Er hat spätantige Errasen." x-fach). Auch mit dem
> v1-Default `large-v3-turbo` bleibt sie als Netz aktiv.

## Confidence-Analyse (v1)
- Aggregiert Wort- zu Satz-Confidence; unter Schwelle → `is_uncertain = true`.
- Schwelle liegt zentral in `domain`-Policy und wird an echten Transkripten kalibriert.
- Die feineren Confidence-Stufen (Kap. 11) sind v2 (für Vorschlags-Features).

## Nutzerkontrolle
- Unsichere Stellen sind in der UI hervorgehoben; ein Klick springt via `audio_ref` zur
  Audiostelle → der Nutzer kann hören und **korrigieren**.
- Eine Nutzerkorrektur setzt `edited_by_user = true` (Quelle „human") und überschreibt die
  KI-Confidence — nachgelagerte Schritte (Suche, Zusammenfassung) nutzen die korrigierte Fassung.

## Wirkung auf die Zusammenfassung
- Als unsicher markierte Passagen werden von der Summary **nicht als Fakt** behandelt
  (der strenge Prompt aus Kap. 11 stützt das; in Spike A bestätigt).

## Bewusst NICHT in v1 (erst v2)
Erweiterte Marker: Fachbegriffe, Zahlen, Datumsangaben, Formeln, mehrere Sprecher, Echo,
starke Nebengeräusche, abgeschnittene Wörter. Diese verfeinern die Qualitätsanzeige und
speisen später die Knowledge-Extraction/Vorschläge — für den v1-Kernloop genügt die
Confidence-basierte Markierung + ASR-Guardrails.
