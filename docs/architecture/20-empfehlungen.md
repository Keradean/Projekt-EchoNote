# 20 — Konkrete Empfehlungen mit Begründung

Zusammenführung der Entscheidungen zu priorisierten Handlungsempfehlungen. Reihenfolge
= empfohlene Umsetzungspriorität.

## Technische Kern-Empfehlungen (bestätigt in Schritt B)
1. **Flutter** als einzige Codebasis (Linux/Windows/Android/iOS), FFI-fähig.
   *Begründung:* einzige Option mit echtem Linux-Desktop + `dart:ffi` für native KI.
2. **Asymmetrisches KI-Ausführungsmodell:** Desktop = Python-Sidecar (loopback, GPU),
   Mobile = FFI (whisper.cpp/llama.cpp/ONNX).
   *Begründung:* nutzt das reife Desktop-ML-Ökosystem und garantiert zugleich volle
   Offline-Funktion auf Mobile. **Folgenreichste Entscheidung** — früh validieren.
3. **Opus-Aufnahme** (16 kHz mono, 24–32 kbps, 5-min-Segmente) mit `fsync`/Finalisierung
   + PCM-Ringpuffer.
   *Begründung:* beste Balance Größe/Energie/Qualität + belastbare Crash-Sicherheit.
4. **Transkription zweigleisig:** faster-whisper (GPU) + whisper.cpp (Mobile/CPU), mit
   VAD-Gate und Logprob-Confidence.
   *Begründung:* Qualität + Geschwindigkeit je Hardware, ohne Cloud; Anti-Halluzination.
5. **Ein verschlüsselter Store:** Drift/SQLite + FTS5 + sqlite-vec + SQLCipher.
   *Begründung:* Struktur, Volltext und Vektoren in einer verschlüsselten Datei; aktiv
   gepflegt (Isar abgelehnt).
6. **llama.cpp/GGUF** als LLM-Kern, **ONNX** für Hilfsmodelle (Embeddings/VAD/OCR).
   *Begründung:* Portabilität Server→Smartphone mit einer Modellfamilie.
7. **RAG mit Hybridsuche** (BM25 + Vektor) und **Quellenpflicht**.
   *Begründung:* belegbare, zitierfähige Antworten; stützt „keine Halluzinationen“.
8. **Sync optional & dateibasiert** (Nextcloud/WebDAV/Syncthing) mit **E2E**.
   *Begründung:* Datenhoheit, kein BaaS-Lock-in, nutzt Projekt-als-Ordner-Struktur.

## Prozess-/Qualitäts-Empfehlungen
9. **Anti-Halluzinations-Policies in `domain` kodieren** (Confidence-Schwellen,
   Quellenpflicht) — als testbare, zentrale Regeln, nicht verstreut in der UI.
10. **Clean Architecture + Interface-Kopplung** konsequent: Engines nur über Interfaces
    → Austauschbarkeit (Modelle, Sync-Provider) ohne Kernumbau.
11. **CI/CD (GitHub Actions)** inkl. plattformweiser Sidecar-Builds (PyInstaller) und
    Golden-Tests früh aufsetzen — das Sidecar-Packaging ist das größte Umsetzungsrisiko.
12. **Lokales, redigiertes Logging** + opt-in Crash/Telemetrie — Beobachtbarkeit ohne
    Datenschutzbruch.

## Umsetzungsreihenfolge (verweist auf Roadmap, Kap. 16)
- **Zuerst MVP-Kern** (Aufnahme→Transkript→Suche) hart machen — er trägt das
  Nutzenversprechen und die Zuverlässigkeit.
- **Dann** Wissens-/Lernfunktionen (Beta/v1.0), **zuletzt** Team/Cloud/Erweiterbarkeit.

## Bewusste Nicht-Entscheidungen (offen gelassen)
- **Konkretes Team-Backend** (Appwrite vs. self-hosted Supabase): erst bei Enterprise-
  Bedarf, hinter `SyncEngine`.
- **Parakeet/NeMo** als optionales Hochleistungs-ASR-Backend: später, nicht Standard.

## Nächster Schritt (Phase 2)
Nach Freigabe dieser Architektur: **MVP-Roadmap in Tickets** überführen
(Entwicklungsplan, Schnitt der ersten Iterationen) — weiterhin **kein Code**, bis
Datenmodell, Schnittstellen und Verantwortlichkeiten je Ticket konkret sind.
