# 00 — MVP-Scope (Phase 0, GATE)

> **Status: Entwurf zur Freigabe.** Es folgt nichts weiter, bevor du „Scope frei" sagst.
> Grundlage: Briefing (`projekt-echonote.md`) + `B-technologieentscheidungen.md`.
> Kernprinzipien gelten durchgängig: **keine Halluzinationen · Privacy-First · Offline-First**.

---

## Hardware-Profile (CEILING vs. FLOOR)

„Bestanden" heißt: **läuft akzeptabel auf dem FLOOR**. Auf dem CEILING darf es zusätzlich glänzen.

| Profil | CPU | RAM | GPU / VRAM | Inferenz-Pfad |
|--------|-----|-----|------------|---------------|
| **CEILING** (erkannte Dev-Maschine) | 16 C / 32 T | 31 GiB | RTX 4080, **16 GB VRAM**, CUDA | GPU (faster-whisper CUDA, LLM GPU-offload) |
| **FLOOR** (Annahme, konservativer Laptop) | ~4 C / 8 T, moderne Mittelklasse (AVX2) | **16 GB** gesamt (~6–8 GB nutzbar für EchoNote) | **keine nutzbare dedizierte GPU** → **CPU-only** | CPU (kleines Whisper-Modell, kleines GGUF-LLM) |

### Gate-0-Ergebnis (freigegeben)
- **Scope frei** mit einer Reihenfolge-Änderung: **SQLCipher/Verschlüsselung at rest raus
  aus v1** → **erstes v1.1-Ticket**. v1 speichert zunächst **unverschlüsselt lokal**
  (Plain-SQLite); Verschlüsselung folgt direkt danach. Rest des Schnitts unverändert.
- **FLOOR bestätigt: 16 GB RAM, CPU-only, keine dGPU.** Nicht strenger (8 GB würde die
  belegte Zusammenfassung unmöglich machen / Halluzination erzwingen). Nicht großzügiger:
  **iGPU/Vulkan = Bonus-Speedup, keine Anforderung.**
- **Pass-Kriterium für alle Spikes:** korrektes, **treues** Ergebnis **offline auf dem
  FLOOR**. **Langsam/asynchron ist erlaubt — Echtzeit ist NICHT gefordert.** Der Use Case
  (erst aufnehmen, danach transkribieren) ist ohnehin async; ein Spike scheitert nicht,
  nur weil er auf CPU nicht in Echtzeit läuft.

**Konsequenz (Modell-Tiering, schon hier festgehalten):**
- CEILING-Transkription: `faster-whisper large-v3-turbo` (GPU).
- FLOOR-Transkription: kleines Whisper-Modell auf CPU (`small`/`base`) — in Phase 1, Spike B validiert.
- FLOOR-LLM: **kleines** quantisiertes GGUF (grob 3–8B, Q4), das in ~6 GB RAM passt — in Phase 1, Spike A validiert (der riskanteste Punkt).

---

## Feature-Inventar & Einordnung (v1 / v2 / später)

Alle Features aus dem Briefing (Phase 1–3 + Ergänzungen). „später" = Produkt-/
Mehrgeräte-/Enterprise-Phase.

### Aufnahme & Audio
| Feature | Kat. | Begründung v1 (ein Satz) |
|---------|------|---------------------------|
| Aufnahme (Opus, segmentiert, crash-sicher, kontinuierliches Schreiben) | **v1** | Ohne verlässliche Aufnahme gibt es kein Produkt — das ist die Wurzel des Kernloops. |
| VAD-Gating (Sprache/Stille trennen) | **v1** | Zwingend für „keine Halluzinationen": verhindert Whisper-Erfindungen auf Stille. |
| Silence Detection / Chunking (= Segmentierung) | **v1** | Fällt mit Segmentierung + VAD zusammen, schon für Crash-Sicherheit nötig. |
| 8–12 h Langzeitaufnahme, minimaler Akku | v2 | Für Desktop-Lernbetrieb reichen ~2–3 h; extreme Langzeit/Akku ist Mobil-/Feld-Thema. |
| Noise Reduction | v2 | Qualitäts-Bonus; VAD + gutes Modell tragen den Kernloop zunächst. |
| Loudness Normalization / Pegelkontrolle | v2 | Verbesserung, nicht kernentscheidend für Verständlichkeit. |
| Speaker Segmentation / Diarization | v2 | Wertvoll bei Meetings, aber für Solo-Vorlesung entbehrlich. |

### Transkription & Qualität
| Feature | Kat. | Begründung v1 |
|---------|------|----------------|
| Transkription (faster-whisper GPU / Whisper CPU) | **v1** | Herzstück; ohne Transkript kein Lernwert. |
| Zeitstempel je Satz (Start/Ende) | **v1** | Ermöglicht Sprung zur Originalstelle — Kern der Nachvollziehbarkeit. |
| Confidence je Satz + `[Unklare Passage]`-Markierung | **v1** | Direkte Umsetzung von „keine Halluzinationen". |
| Sprung Transkript → Audiostelle | **v1** | Der zentrale Nutzen beim Nacharbeiten einer Vorlesung. |
| Erweiterte Quality-Marker (Fachbegriffe, Zahlen, Formeln, Echo …) | v2 | Verfeinerung; Confidence-Grundmarkierung reicht für v1. |

### Wissen, Lernen, Chat
| Feature | Kat. | Begründung v1 |
|---------|------|----------------|
| Zusammenfassung (eine Stufe, transkriptbasiert, ehrliche Unsicherheit) | **v1** | Der eigentliche Lern-Mehrwert ggü. reinem Recorder; zugleich Spike-A-Prüfstein. |
| Volltextsuche über Transkripte (FTS5) | **v1** | „Wo kam X dran?" — Kernnutzen beim Lernen, billig via FTS5. |
| Mehrstufige Zusammenfassung (Kurz/Mittel/Ausführlich/Prüfung/Wissenschaftlich) | v2 | Eine Stufe zeigt zuerst, dass Treue überhaupt trägt. |
| RAG-Chat mit Quellen | v2 | Hoher Wert, aber erst sinnvoll, wenn Transkript+Index+LLM stabil stehen. |
| Karteikarten (SRS) | v2 | Baut auf Wissensobjekten auf, die v1 noch nicht erzeugt. |
| Quiz-Generierung | v2 | Wie Karteikarten — Lernvertiefung nach dem Kern. |
| Knowledge Extraction (Termine, Aufgaben, Definitionen, Formeln, Personen …) | v2 | Eigene, fehleranfällige Pipeline; erst nach solidem Transkript. |
| Kalender-Erkennung + Vorschläge + Integration (CalDAV/OS) | v2 | Setzt Knowledge Extraction voraus. |
| To-Dos / Deadlines / Lernplanung | später | Erweiterung der Extraction-Idee, weit hinter dem Kern. |
| OCR / Tafelbild / PDF / Formeln → LaTeX | später | Zweiter Eingabekanal; großer Aufwand, nicht für den Audio-Kernloop nötig. |

### Speicherung & Sicherheit
| Feature | Kat. | Begründung v1 |
|---------|------|----------------|
| Projekt = Ordner (audio/transcript/summary/…) | **v1** | Einfaches, kopier-/sicherbares Speichermodell — Fundament aller Daten. |
| Speicherort wählbar (Desktop) | **v1** | Nutzer bestimmt, wo Daten liegen — direkt aus Privacy-First. |
| Lokale Plain-SQLite-DB (unverschlüsselt) | **v1** | Trägt den Kernloop; Verschlüsselung ist orthogonal und darf ihn nicht blockieren. |
| Verschlüsselte DB at rest (SQLCipher) | **v1.1** | Aus v1 herausgelöst: beweist nichts über Record→Transkript→Summary; folgt als allererstes v1.1-Ticket direkt nach grünem Kernloop. |
| Schlüsselverwaltung (Linux: libsecret) | **v1.1** | Gehört zu SQLCipher; zusammen mit der Verschlüsselung. |
| Export MD / JSON | **v1** | Datenportabilität/Backup mit minimalem Aufwand (DSGVO-Grundrecht). |
| Projekt sicher löschen (inkl. Schlüssel) | **v1** | Kontrolle über eigene Daten; einfache, aber wichtige Zusage. |
| Export PDF / DOCX / HTML | v2 | Komfort-Formate; MD/JSON deckt v1 ab. |
| Verschlüsselte Backups | v2 | Wichtig, aber nach dem Kernloop; DB-Verschlüsselung schützt bereits. |
| DSGVO-Vollkonzept (AV-Verträge, Regionen) | später | Erst relevant bei Verkauf/optionaler Cloud. |

### Plattform, Sync, Skalierung
| Feature | Kat. | Begründung v1 |
|---------|------|----------------|
| Linux-Desktop | **v1** | Deine Maschine, GPU vorhanden, einfachstes Setup ohne Installer. |
| Windows-Desktop + Packaging (PyInstaller) | später | Erst wenn jemand außerhalb deines Rechners installiert. |
| Mobile (Android/iOS) + whisper.cpp/llama.cpp via FFI | später | Eigene, schwere Baustelle; Aufnahme geht zunächst am Desktop. |
| Sync (Nextcloud/WebDAV/Syncthing) + E2E | später | „Cloud nie Voraussetzung" — kommt hinter der fertigen Abstraktion. |
| Opt-in Cloud-Transkription (Deepgram etc.) | später | Nur wenn je gewünscht; widerspricht sonst Offline-First-Fokus. |
| Teams / Cloud-Backend / Web / REST / CLI / MCP / Agenten / Plugins | später | Enterprise-Ausbau, hinter stabilen Interfaces. |
| Modell-Management-UI | v2 | Internes Tiering ist v1; komfortable Verwaltung/Download später. |

---

## v1-Definition — „Der Nutzer kann …"

1. … eine Vorlesung (bis mehrere Stunden) **aufnehmen**, ohne Datenverlust bei Absturz.
2. … die Aufnahme **lokal transkribieren** lassen — mit Satz-Zeitstempeln und Confidence.
3. … unsichere Stellen als **`[Unklare Passage HH:MM:SS]`** erkennen, statt erfundener Lückenfüller.
4. … im Transkript **volltextsuchen** und per Klick **zur Audiostelle springen**.
5. … eine **transkriptbasierte Zusammenfassung** erzeugen, die nichts erfindet und Unsicherheit ehrlich kennzeichnet.
6. … alles **lokal** speichern (Projekt-Ordner + Plain-SQLite-DB) und als **MD/JSON exportieren** oder ein Projekt sicher **löschen**. *(Verschlüsselung at rest folgt als erstes v1.1-Ticket.)*

**Alles davon offline, auf Linux-Desktop — und akzeptabel auch auf dem FLOOR-Profil.**

## Explizite Nicht-Ziele (v1)
- Kein RAG-Chat, keine Karteikarten/Quiz, keine Knowledge Extraction, kein Kalender.
- Keine Diarization, keine Kapitelerkennung, kein OCR.
- Keine mehrstufigen Zusammenfassungen (nur eine Stufe).
- Kein Mobile, kein Windows, kein Installer, kein Sync/Cloud.
- Kein PDF/DOCX/HTML-Export, keine verschlüsselten Backups.
- Keine Noise Reduction / Loudness-Normalisierung (nur VAD-Gating).

## Erfolgskriterien
- **Funktional:** Ein realer 60–90-min-Vorlesungsmitschnitt durchläuft den kompletten
  v1-Loop (Aufnahme → Transkript → Suche/Sprung → Zusammenfassung → Export) fehlerfrei.
- **Prinzip „keine Halluzinationen":** In einem Testtranskript mit bewusst unklaren Stellen
  markiert das System diese, statt sie zu erfinden; die Zusammenfassung fügt keine nicht
  belegten Fakten hinzu.
- **FLOOR-Kriterium (entscheidend):** Maßstab ist **Korrektheit/Treue offline**, **nicht Tempo**.
  - Transkription eines 90-min-Mitschnitts auf **CPU-only** mit noch nutzbarer Qualität —
    **asynchron/langsam erlaubt, keine Echtzeit gefordert** (der Ablauf ist ohnehin
    „erst aufnehmen, dann transkribieren").
  - Zusammenfassung mit **kleinem GGUF-LLM in ~6 GB RAM** treu und ohne Erfindung
    (finale Schwelle wird in Spike A festgelegt).
  - Peak-RAM des v1-Betriebs bleibt im FLOOR-Budget (~6–8 GB nutzbar).
- **Zuverlässigkeit:** Harter Absturz während der Aufnahme kostet höchstens wenige
  Sekunden Audio (Recovery), nicht ein ganzes Segment.
- **Privacy:** Im v1-Betrieb verlässt kein Byte Audio/Transkript das Gerät (offline prüfbar).
- **Alltagstest:** Du nutzt EchoNote selbst regelmäßig für echte Vorlesungen und ziehst
  es dem bisherigen Vorgehen vor.

## v1-Ablauf (Flussdiagramm)

```mermaid
flowchart TD
    A[Mikrofon] --> B[Aufnahme: Opus, 5-min-Segmente<br/>fsync + Crash-Recovery]
    B --> C[/audio: part_001.opus …/]
    C --> D[VAD-Gating<br/>Sprache vs. Stille]
    D --> E{Inferenz-Pfad?}
    E -->|CEILING: GPU| F[faster-whisper large-v3-turbo]
    E -->|FLOOR: CPU-only| G[Whisper small/base CPU]
    F --> H[Transkriptsätze<br/>Text · Start/Ende · Confidence]
    G --> H
    H --> I[Quality: unsichere Stellen<br/>als Unklare Passage markieren]
    I --> J[(Verschlüsselte DB<br/>Drift + SQLCipher + FTS5)]
    J --> K[Transkript-Ansicht<br/>Klick → Audiosprung]
    J --> L[Volltextsuche FTS5]
    J --> M[Zusammenfassung<br/>kleines GGUF via llama.cpp<br/>nur belegt, Unsicherheit markiert]
    K --> N[Export MD/JSON<br/>oder Projekt sicher löschen]
    L --> N
    M --> N
```

---

## Nach der Freigabe (Vorschau, nicht Teil dieses Gates)
Phase 1 validiert mit drei Wegwerf-Spikes gegen den FLOOR:
**A)** Halluzinationsfreiheit mit kleinem lokalem LLM · **B)** faster-whisper Qualität/Tempo
(CEILING + CPU-Floor) · **C)** Desktop-Python-Sidecar minimal lauffähig.

> **STOPP — bitte Scope prüfen.** Sag „Scope frei" (und bestätige/ändere das FLOOR-Profil),
> dann gehe ich zu Phase 1 über. Vorher schreibe ich nichts weiter.
