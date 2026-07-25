# 09 — Offline-Strategie & Modell-Tiering (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Grundsatz
Alle v1-Funktionen laufen **vollständig ohne Internet**: Aufnahme, Speicherung,
Transkription, Suche, Zusammenfassung, Export. Netz wird nur einmalig für den
**Modell-Download** genutzt (mit Nutzerbestätigung); danach nie mehr nötig.

## Modelle in v1
| Rolle | Modell | Größe | Runtime |
|-------|--------|-------|---------|
| Transkription | whisper.cpp **`large-v3-turbo`** (GGML) | ~1,5 GB | whisper.cpp, CPU |
| Zusammenfassung | **Qwen2.5-7B-Instruct Q4_K_M** (GGUF) | ~4,7 GB | llama.cpp, CPU |
| (Notfall-Fallback) | whisper.cpp `small` | ~0,47 GB | whisper.cpp, CPU |

- **Download mit Bestätigung** (Größe + Quelle anzeigen), **Integritätsprüfung** per
  SHA-256 nach dem Laden.
- Speicherort außerhalb der Projektdaten; `ModelManager` zeigt Größen und erlaubt Löschen.

## Hardware-Erkennung & Tiering (v1)
`ModelManager` erkennt beim Start CPU/RAM und wählt den Pfad. v1-Zielplattform ist
**Linux-Desktop, CPU-only**; GPU-Beschleunigung (faster-whisper) ist **v2** (Sidecar).

| Erkannt | Transkription | Zusammenfassung |
|---------|---------------|-----------------|
| FLOOR erfüllt (≥16 GB RAM) | `large-v3-turbo` | Qwen2.5-7B-Q4 |
| Sehr wenig RAM (<~12 GB frei) | `small` **mit Qualitätswarnung** | 7B falls möglich, sonst Summary vertagen |

> Die Untergrenzen stammen direkt aus den Spikes: 7B ist die kleinste **sichere**
> Summary-Klasse (3B halluziniert), `large-v3-turbo` die brauchbare Transkriptionsstufe
> (`small` verstümmelt Fachbegriffe + schleift).

## Sequenzielles Modell-Laden (v1-Kernmechanismus)
Auf 16 GB RAM sind Whisper (~2 GB) und 7B-LLM (~7,9 GB) **nicht koresident** tragbar.
`ModelManager` erzwingt:
```
Whisper laden → alle Segmente transkribieren → Whisper ENTLADEN
             → LLM laden → zusammenfassen → LLM entladen
```
- Peak-RAM bleibt so ~≤ 8 GB (nur ein großes Modell aktiv) statt ~10 GB koresident.
- Der Ablauf ist ohnehin sequenziell (erst transkribieren, dann zusammenfassen) — die
  Einschränkung kostet keine Funktion.

## Degradationspfade (nie „kaputt", sondern „kleiner/später")
- **Kein Modell vorhanden & offline:** Aufnahme + Speicherung + Volltextsuche über bereits
  vorhandene Transkripte bleiben nutzbar; neue Segmente bleiben `pending` und werden
  nachgeholt, sobald das Modell da ist.
- **Zu wenig RAM:** kleineres Whisper-Modell + Warnung; Zusammenfassung ggf. vertagen statt
  Absturz.
- **Transkription/Summary schlägt fehl:** isoliert je Segment/Projekt, Retry mit Backoff
  (Kap. 13); die Aufnahme ist nie betroffen.

## Erstinbetriebnahme
Beim ersten Start lädt der Nutzer die v1-Modelle (bestätigt). Danach ist EchoNote dauerhaft
offline voll funktionsfähig. Ein optionales Bundling eines Basis-Sets kann später ergänzt
werden.
