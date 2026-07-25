# 18 — Performance-Optimierungen

Ziel: 8–12 h Aufnahme bei geringem Akku-/Speicherverbrauch **und** hoher
Transkriptionsdurchsatz auf der jeweiligen Hardware.

## Aufnahme (Energie & Speicher)
- **Opus-Encoding on-the-fly** (16 kHz mono, 24–32 kbps) statt WAV → ~10× kleiner,
  minimale CPU-Last.
- **Segmentierung** reduziert offenen Zustand und ermöglicht frühe Weiterverarbeitung.
- **Nativer, hochpriorisierter Audiopfad** entkoppelt von UI/Transkription;
  Vordergrund-Service auf Android, Background-Audio-Modus auf iOS.
- Vorverarbeitung (Noise Reduction/VAD) nur so schwer wie nötig; auf Mobile ggf.
  leichtere Filter.

## Transkription (Durchsatz)
- **Desktop-GPU:** faster-whisper/CTranslate2 mit Int8/FP16-Quantisierung; large-v3-turbo
  für Speed nahe large-Qualität.
- **Batch-/Pipeline-Parallelität:** mehrere Segmente parallel, während neue aufgenommen
  werden (Queue). Nutzt GPU aus, ohne die Aufnahme zu stören.
- **Mobile:** whisper.cpp mit quantisierten GGUF (z. B. q5); Modellgröße nach Gerät.
- **VAD** kürzt Stille → weniger zu transkribierende Audiozeit.

## LLM/RAG
- **Kontext klein halten:** nur Top-k belegte Passagen in den Prompt (Hybridsuche),
  nicht das ganze Transkript → schneller + weniger Halluzinationsfläche.
- **Streaming-Antworten** für gefühlte Latenz.
- **Modell-Preloading**/Warmhalten im Sidecar; Cold-Start vermeiden.

## Datenbank/Suche
- **FTS5** für schnellen Volltext; **sqlite-vec** für Vektorsuche im selben Store;
  Hybrid-Fusion statt teurer Doppelabfragen.
- Indizes auf Fremdschlüssel/Status/Zeit; WAL-Modus; Batch-Inserts beim Transkript-Merge.

## Speicher-/RAM-Budget
- Modelle nach Bedarf laden/entladen (`model_manager`); nur aktive Modelle im RAM.
- Große Ergebnismengen paginiert; Isolates für schwere Dart-Arbeit.

## Akku (Mobile)
- Transkription bevorzugt bei Netz/Ladezustand oder auf Nutzerwunsch (konfigurierbar),
  um im Aufnahmebetrieb Energie für die Aufnahme zu priorisieren.
- Reduzierte Modell-/Batch-Größen im Akkubetrieb.

## Messung
- Kennzahlen aus Kap. 14 (x-Echtzeit-Faktor, Ladezeiten, RAM/GPU) lokal sichtbar, um
  Regressionen früh zu erkennen; Benchmark-Skripte in `scripts/`.
