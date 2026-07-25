# Phase 1 — Zusammenfassung der Risiko-Spikes (GATE)

> **Status: alle drei Spikes abgeschlossen.** Wartet auf Freigabe für Phase 2
> (gezielte Architektur-Kapitel, nur v1-Scope). Details: `REPORT-A/B/C-*.md`.
> Alles gemessen **offline, CPU-only**, gegen das **FLOOR-Profil** (16 GB RAM, keine dGPU).

## Ergebnis-Überblick

| Spike | Frage | Ergebnis |
|-------|-------|----------|
| **A — Halluzination** | Kleines GGUF-LLM treu + ehrlich? | **7B PASS, 3B FAIL** |
| **B — Transkription** | whisper.cpp CPU Qualität/Tempo? | **large-v3-turbo PASS, small FAIL** |
| **C — Sidecar** | Loopback+Token+Orchestrierung? | **PASS** (dependency-frei) |

## Harte Zahlen (CPU-only, 8 Threads)
| Komponente | Wahl | Tempo | Peak-RAM |
|-----------|------|-------|----------|
| Summary-LLM | Qwen2.5-**7B** Q4 | ~37 s / Vorlesung | **7,9 GB** |
| (zu klein) | Qwen2.5-3B Q4 | 18 s | 3,4 GB → **halluziniert** |
| Transkription | whisper **large-v3-turbo** | **2,9× Echtzeit** (89 min → ~31 min) | **2,0 GB** |
| (zu klein) | whisper small | 7,5× Echtzeit | 0,9 GB → **verstümmelt + Schleife** |

## Architektur-Konsequenzen für v1 (fließen in Phase 2 ein)

1. **Summary-LLM-Untergrenze = 7B-Klasse.** 3B ist für „keine Halluzinationen" unsicher
   (erfand einen bestätigten Termin). v1-Default: Qwen2.5-7B-Instruct Q4. (verfeinert B-4)
2. **Transkriptions-Default = large-v3-turbo.** `small` verstümmelt Fachbegriffe und
   produziert Wiederholungsschleifen → nur Ultra-Low-Resource-Fallback mit Warnung. (B-3)
3. **Sequenzielles Modell-Laden ist v1-PFLICHT.** 7B (7,9 GB) + Whisper (2 GB) + OS + App
   passen nicht sicher in 16 GB. Ablauf: *Whisper laden → transkribieren → entladen →
   LLM laden → zusammenfassen*. Neuer Kern-Anforderungspunkt für `model_manager`.
4. **Anti-Halluzination gehört auch in die ASR:** small-Schleife zeigt, dass VAD-Gating +
   Wiederholungs-/`no_speech`-Behandlung Pflicht sind — nicht nur LLM-seitig. (B-2/Kap.11)
5. **Python-Sidecar ist NICHT auf dem v1-Kritikpfad.** Native whisper.cpp + llama.cpp
   tragen v1 auf dem CPU-FLOOR (via FFI/Subprozess). Sidecar-Mechanik ist validiert, aber
   seine Rechtfertigung (faster-whisper GPU, Diarization, OCR) ist **v2/CEILING**.
   → **v1 auf Linux-Desktop ohne Python-Bundling** — deutliche Auslieferungs-Vereinfachung.
   (präzisiert B-6)
6. **Tempo ist kein Risiko** (async): Transkription 3–7× Echtzeit, Summary Sekunden.
7. **Prompt-Guardrails reichen** für 7B-Treue (strenger System-Prompt + `temp 0`);
   separate belegbasierte Verifikationsschicht bleibt optional (v2).

## Nicht widerlegte Annahmen / offene Punkte
- Qualität an **einer** (echten, repräsentativen) Vorlesung geprüft → vor v1-Fixierung mit
  1–2 weiteren gegenprüfen.
- Wall-Clock ist optimistisch (Dev-CPU > FLOOR-Laptop); RAM ist FLOOR-gültig. Selbst bei
  halbem Tempo bleibt turbo praxistauglich.
- 89-min-Volllauf optional als Hintergrund-Bestätigung nachlieferbar.

## Vorschlag für Phase 2 (nur v1-relevante Kapitel)
Aufbauend auf B + diesen Ergebnissen, in kleinen Batches mit Zwischencheck:
**01** Exec Summary (v1) · **02** Gesamtarchitektur (v1, **sidecar-frei**) · **03**
Komponenten (v1-Teilmenge) · **04** Datenfluss (v1) · **05** Datenmodell (v1,
Plain-SQLite) · **06** interne Schnittstellen (FFI/Subprozess-Gateway, **kein Sidecar**) ·
**09** Offline + **Modell-Tiering & sequenzielles Laden** · **11** KI-Pipeline (v1:
Transkription→Confidence→Summary, Anti-Halluzination) · **12** Qualitätskontrolle (v1) ·
**13** Fehlerbehandlung (v1: Aufnahme-Recovery) · **15** Projektstruktur (v1) ·
**16** Roadmap (v1 / v1.1-SQLCipher / v2).
*(08 Sicherheit, 10 Sync, 14 Logging, 17–20 nur, soweit sie v1 berühren.)*

Die früher in dieser Session geschriebenen Kapitel `01`–`20` sind **überholte Entwürfe**
und werden in Phase 2 v1-fokussiert neu geschrieben (nicht gelöscht, bis ersetzt).
