# spikes/ — WEGWERF-CODE (keine Produktion)

> **Alles hier ist Wegwerf-Code für Phase-1-Risiko-Spikes.** Ziel ist ausschließlich
> Erkenntnis: Tragen die schwer umkehrbaren Annahmen aus `docs/architecture/`? Nichts
> davon geht in die spätere Codebasis über. Kein Anspruch auf Sauberkeit, Tests oder Stil.

## Hardware-Profile (aus `docs/architecture/00-MVP-SCOPE.md`)
- **CEILING** (Dev-Maschine): RTX 4080 16 GB VRAM (CUDA), 16C/32T, 31 GiB RAM.
- **FLOOR** (Zielboden): 16 GB RAM, **CPU-only**, keine dGPU. iGPU/Vulkan = Bonus, keine Anforderung.

## Pass-Kriterium (für ALLE Spikes)
Korrektes, **treues** Ergebnis **offline auf dem FLOOR**. **Langsam/asynchron erlaubt —
Echtzeit ist NICHT gefordert.** Ein Spike scheitert nicht, nur weil er auf CPU nicht in
Echtzeit läuft.

## Spikes
| Spike | Frage | Status |
|-------|-------|--------|
| **A — Halluzination** | Fasst ein FLOOR-taugliches kleines GGUF-LLM (llama.cpp) ein deutsches Transkript **treu** zusammen und markiert Unsicherheit ehrlich, ohne zu erfinden? | **fertig: 7B PASS, 3B FAIL** → `REPORT-A-hallucination.md` |
| **B — Transkription** | **whisper.cpp CPU-only** (FLOOR-Pfad) Qualität/Tempo bei echtem deutschem Audio, Modelle small + large-v3-turbo | **fertig: turbo PASS, small FAIL** → `REPORT-B-transcription.md` |
| **C — Sidecar** | Desktop-Python-Sidecar minimal lauffähig (loopback, token-auth) | **fertig: PASS** → `REPORT-C-sidecar.md` |

Reports: `spikes/REPORT-<name>.md`.
