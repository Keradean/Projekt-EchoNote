# EchoNote — v1-Architektur (Gesamtdokument)

> Zusammengeführt aus `docs/architecture/`. Enthält Schritt B (Technologie-
> entscheidungen) und die **v1-fokussierten** Kapitel (Phase 2). Kapitel außerhalb
> des v1-Scopes (07/10/14/17–20) sind hier bewusst ausgelassen.

---

## Inhalt

- Schritt B — Technologieentscheidungen
- 01 — Executive Summary (v1)
- 02 — Technische Gesamtarchitektur (v1)
- 03 — Komponentenübersicht (v1)
- 04 — Datenfluss (v1)
- 05 — Datenmodell (v1)
- 06 — Interne Schnittstellen (v1)
- 08 — Sicherheitskonzept (v1)
- 09 — Offline-Strategie & Modell-Tiering (v1)
- 11 — KI-Pipeline (v1)
- 12 — Qualitätskontrolle (v1)
- 13 — Fehlerbehandlung (v1)
- 15 — Projektstruktur (v1)
- 16 — Roadmap (v1 → v1.1 → v2 → später)

---

# Schritt B — Technologieentscheidungen

> **Status:** Freigabe-Gate. Diese Entscheidungen bilden das Fundament für die
> vollständige Architektur (Schritt A, Kapitel 01–20). Bitte prüfen und
> freigeben, bevor A darauf aufbaut.

## Vorbemerkung zur Methodik

Jede Entscheidung folgt dem geforderten Schema:
**Problem → Anforderungen → Optionen (Vergleichstabelle) → Vor-/Nachteile →
Empfehlung → technische Begründung.**

Bewertet wird in dieser Prioritätsreihenfolge: **Datenschutz > Zuverlässigkeit >
Datenqualität > Offlinefähigkeit > Wartbarkeit > Performance > Skalierbarkeit >
Entwicklungsgeschwindigkeit > Kosten.**

Die im Ausgangs-Briefing vorgezeichneten Präferenzen wurden **ergebnisoffen neu
bewertet**. Wo die Vorgabe bestätigt wird, geschieht das mit Begründung; wo
widersprochen wird, ist es ausdrücklich markiert (⚠️ **Abweichung/Präzisierung**).

Die zentrale, alles prägende Rahmenannahme lautet: **Desktop-first mit GPU**. Das
führt zu einer bewusst **asymmetrischen KI-Architektur** (Desktop ≠ Mobile), die
sich durch mehrere Entscheidungen zieht.

---

## Entscheidung 1 — Frontend-Framework

### Problem
Eine Codebasis soll vier Plattformen bedienen (Android, iOS, Windows, Linux),
tief mit nativer Audio-Aufnahme interagieren und über FFI native C/C++-Bibliotheken
(whisper.cpp, llama.cpp, SQLCipher, sqlite-vec) ansprechen.

### Anforderungen
- Echter Desktop-Support für **Linux und Windows** (nicht nur mobil).
- Stabile **FFI-Brücke** zu C/C++-Bibliotheken (KI-Inferenz).
- Zugriff auf native **Hintergrund-Audioaufnahme** über Stunden.
- Eine wartbare Codebasis, langfristig.

### Optionen

| Kriterium | Flutter | React Native |
|-----------|---------|--------------|
| Datenschutz (lokal, keine Web-Runtime) | ✅ Kompiliert nativ | ⚠️ JS-Bridge, größere Angriffsfläche |
| Desktop Linux | ✅ Offiziell unterstützt | ❌ Kein offizieller Support |
| Desktop Windows | ✅ Offiziell unterstützt | ⚠️ Community (`react-native-windows`) |
| FFI zu C/C++ | ✅ `dart:ffi`, ausgereift | ⚠️ JSI/TurboModules, aufwändiger |
| Native Audio/Hintergrund | ✅ Platform-Channels | ✅ Native Module |
| UI-Konsistenz plattformübergreifend | ✅ Eigene Render-Engine | ⚠️ Native Widgets, mehr Divergenz |
| Ein-Sprachen-Stack | ✅ Dart end-to-end | ⚠️ JS + native je Plattform |
| Reife auf 4 Zielen | ✅ Alle vier | ❌ Linux fehlt |

### Vor-/Nachteile
- **Flutter+:** eine echte Cross-Platform-Engine inkl. Linux/Windows; `dart:ffi`
  ist für die geforderte native KI-Anbindung ideal; konsistente UI; ein Sprach-Stack.
- **Flutter−:** Desktop-Ökosystem jünger als mobil; einige Plugins desktop-seitig dünner.
- **React Native+:** großes Ökosystem, JS-Talent breit verfügbar.
- **React Native−:** **kein offizieller Linux-Desktop-Support** — für dieses Projekt
  ein K.-o.-Kriterium; FFI zu nativen KI-Libs umständlicher; UI-Divergenz höher.

### Empfehlung — **Flutter** ✅ (bestätigt die Vorgabe)
### Begründung
Linux-Desktop ist harte Anforderung; nur Flutter erfüllt sie ohne Fremd-Framework.
`dart:ffi` ist die entscheidende Fähigkeit, um whisper.cpp/llama.cpp/SQLCipher direkt
und ohne Sidecar auf **Mobile** einzubinden (siehe Entscheidung 6). Konfidenz: **hoch.**

---

## Entscheidung 2 — Audioformat & Aufnahmestrategie

### Problem
8–12 h Aufnahmen bei minimalem Speicher-/Akkuverbrauch, hoher Sprachqualität und
absoluter Crash-Sicherheit — bei gleichzeitig guter Eignung als Transkriptions-Input.

### Anforderungen
- Kleine Dateien, geringe CPU-Last beim Encoding.
- Sprachqualität ausreichend für Whisper (Ziel: 16 kHz mono genügt).
- Robust gegen Datenverlust bei Absturz.
- Verlustfreier Export optional möglich.

### Optionen

| Format | Größe (1 h Sprache) | CPU-Encoding | Qualität Sprache | Crash-Robustheit | Eignung |
|--------|--------------------|--------------|------------------|------------------|---------|
| WAV (PCM) | ~110 MB (16 kHz/16 bit) | ✅ trivial | ✅ verlustfrei | ✅ (kein Container-State) | Nur temporär/Export |
| FLAC | ~55 MB | ⚠️ moderat | ✅ verlustfrei | ✅ | Export-Option |
| AAC | ~15–30 MB | ⚠️ moderat, Patente/Encoder | ✅ gut | ⚠️ Container | Kein Vorteil ggü. Opus |
| **Opus** | **~7–15 MB (24–32 kbps)** | ✅ sehr gering | ✅ exzellent für Sprache | ⚠️ Ogg-Page-State | **Standard** |

### Empfehlung — **Opus** als Standard ✅ (bestätigt), mit Präzisierungen
- **Aufnahmeprofil:** Ogg/Opus, **VBR, 16 kHz mono, ~24–32 kbps**, `application=voip`
  bzw. `audio`. Das genügt Whisper (das intern auf 16 kHz mono resampelt) und minimiert
  Speicher/Akku.
- **WAV/FLAC nur als Export**, nicht als Aufnahmeformat.

### ⚠️ Präzisierung zur Crash-Sicherheit (wichtig)
Das Briefing nennt Segmentierung als Vorteil — korrekt, aber der **eigentliche
Grund ist Container-Robustheit**: Eine abgebrochene Ogg/Opus-Datei kann die letzte
Page verlieren. Daher:
- **Segmentlänge 5 min** (konfigurierbar bis 10 min). Kürzer = weniger Verlust bei
  Crash, aber mehr Dateien; 5 min ist ein guter Kompromiss.
- Jedes Segment wird **sauber finalisiert und `fsync`t**, bevor das nächste beginnt.
- Ein **Roh-Ringpuffer** (kurzer PCM/WAV-Scratch der letzten Sekunden) erlaubt die
  Rekonstruktion des *aktuell offenen* Segments nach einem Absturz (siehe Kap. 13).
- Ergebnis: maximaler Verlust bei Absturz ≈ wenige Sekunden, nicht ein Segment.

### Begründung
Opus bietet das beste Verhältnis aus Größe, CPU-Last und Sprachqualität; die
Encoding-Last ist vernachlässigbar (relevant für 12-h-Akku). Konfidenz: **hoch.**

---

## Entscheidung 3 — Transkriptions-Engine

### Problem
Höchste Transkriptionsqualität, offline, datenschutzkonform — auf sehr
unterschiedlicher Hardware (Desktop-GPU bis Smartphone). Zusätzlich **Wort-genaue
Zeitstempel** und **Confidence-Werte** (für Anti-Halluzination und Sprung zur
Aufnahme).

### Anforderungen
- Offline lauffähig (Datenschutz zwingend), Cloud nur opt-in.
- Word-Level-Timestamps + Confidence (Logprobs).
- Mehrsprachigkeit + Fachbegriffe.
- Zwei sehr verschiedene Hardwareklassen bedienbar.

### Optionen

| Engine | Offline | Genauigkeit | Speed (GPU) | Speed (CPU/Mobile) | Timestamps/Confidence | Mehrsprachig | Anmerkung |
|--------|---------|-------------|-------------|--------------------|-----------------------|--------------|-----------|
| Whisper (OpenAI PyTorch) | ✅ | ✅ hoch | ⚠️ langsam | ❌ | ✅ | ✅ | Referenz, ineffizient |
| **faster-whisper (CTranslate2)** | ✅ | ✅ hoch (large-v3) | ✅✅ sehr schnell | ⚠️ ok | ✅ word + logprob | ✅ | **Desktop-GPU-Wahl** |
| **whisper.cpp (GGUF)** | ✅ | ✅ (modellabhängig) | ✅ (CUDA/Vulkan/Metal) | ✅ (quantisiert) | ✅ | ✅ | **Mobile/FFI-Wahl** |
| Whisper large-v3-turbo | ✅ | ✅ nahe large | ✅✅ | ⚠️ | ✅ | ✅ | Als Modell in beiden Engines |
| NVIDIA Parakeet / NeMo | ✅ | ✅✅ (EN top) | ✅✅✅ | ❌ | ✅ | ⚠️ EN-zentriert | Nur NVIDIA, schweres Dep. |
| Deepgram / Azure / Google / AssemblyAI | ❌ Cloud | ✅ hoch | – | – | ✅ | ✅ | **Verletzt Privacy-First → nur opt-in** |

### ⚠️ Kernaussage: Es gibt keine *eine* Engine — die Architektur ist zweigleisig
Wegen der Rahmenannahme (Desktop-first mit GPU) und der Hardware-Spanne:

- **Desktop (GPU):** **faster-whisper** mit **large-v3** bzw. **large-v3-turbo**,
  Word-Timestamps + Logprob-Confidence. Läuft im Python-Sidecar (Entscheidung 6),
  weil CTranslate2 auf GPU deutlich schneller ist als whisper.cpp bei großen Modellen
  und Zusatzschritte (Diarization, fortgeschrittenes VAD) hier ohnehin leben.
- **Mobile & CPU-Fallback:** **whisper.cpp** mit **GGUF small/base** (quantisiert),
  direkt per `dart:ffi` — kein Python nötig. Auf schwachen Geräten `base`, sonst `small`.
- **Cloud-APIs (Deepgram etc.):** nur als **ausdrücklich opt-in** Zusatz, niemals Default.
- **Parakeet/NeMo:** als späteres, optionales Hochleistungs-Backend für englischlastige
  NVIDIA-Nutzer vorgesehen, aber **nicht** Standard (EN-zentriert, schweres Dependency).

### Anti-Halluzinations-Kopplung (zwingend)
Whisper-Modelle halluzinieren bei Stille/Rauschen. Deshalb **kein reiner ASR-Aufruf**,
sondern: **VAD-Gating vorschalten**, `no_speech_threshold`/`logprob_threshold` nutzen,
und die Logprob-Confidence pro Segment/Wort in das Transkriptmodell schreiben. Stellen
unter Schwelle werden als `[Unklare Passage]` markiert (Details Kap. 11/12).

### Empfehlung
**faster-whisper (Desktop-GPU) + whisper.cpp (Mobile/CPU)**, Modell large-v3-turbo
als Desktop-Default, GGUF-small mobil. Konfidenz: **hoch.**

---

## Entscheidung 4 — Lokale LLM-Runtime

### Problem
Zusammenfassung, RAG-Chat und Knowledge Extraction brauchen lokale
LLM-Inferenz — portabel über alle vier Plattformen und ohne schwere Laufzeit.

### Anforderungen
- Läuft auf CPU **und** GPU (CUDA/Vulkan) sowie auf Mobile (ARM).
- In eine ausgelieferte App einbettbar (kein separater Server-Zwang).
- Quantisierte Modelle (RAM-Budget), GGUF-Ökosystem.

### Optionen

| Runtime | Portabilität | Einbettbar (Mobile) | GPU | DX/Modellverwaltung | Rolle |
|---------|--------------|---------------------|-----|---------------------|-------|
| **llama.cpp (GGUF)** | ✅✅ CPU/CUDA/Vulkan/Metal/ARM | ✅ via FFI | ✅ | ⚠️ selbst verwalten | **LLM-Kern (alle Plattformen)** |
| Ollama | ✅ Desktop | ❌ (Daemon) | ✅ | ✅✅ sehr gut | Optionaler Desktop-Komfort-Backend |
| ONNX Runtime | ✅✅ | ✅ | ✅ | ⚠️ für autoregressive LLMs unhandlich | **Hilfsmodelle** (Embeddings/VAD/OCR) |
| Transformers (PyTorch) | ⚠️ schwer | ❌ | ✅ | ✅ | Nur Desktop-Experimente, kein Ship |

### ⚠️ Präzisierung: llama.cpp **und** ONNX Runtime — je nach Modelltyp
- **llama.cpp** ist der **generative LLM-Kern** überall (Chat/Zusammenfassung/
  Extraction), eingebunden per C-API/FFI. Es ist der einzige Kandidat, der von der
  Server-GPU bis zum Smartphone dieselbe Modell-Familie (GGUF) trägt.
- **Ollama** ist ein Wrapper *um* llama.cpp mit exzellenter DX, aber Daemon-basiert
  und nicht mobil einbettbar. → **Nicht als harte Abhängigkeit**, sondern optional:
  Wenn auf dem Desktop ein Ollama läuft, kann EchoNote es als Backend nutzen; der
  Auslieferungsstandard bleibt eingebettetes llama.cpp.
- **ONNX Runtime** ist die richtige Wahl für **nicht-generative Hilfsmodelle**:
  Embeddings (Entscheidung 8), VAD (Silero), OCR — portabel, ohne Python.
- **Transformers/PyTorch** wird **nicht** ausgeliefert (zu schwer, nicht mobil).

### Empfehlung
**llama.cpp/GGUF als LLM-Kern, ONNX Runtime für Hilfsmodelle**, Ollama optional auf
Desktop. Konfidenz: **hoch.**

---

## Entscheidung 5 — Lokale Datenbank

### Problem
Strukturierte, relationale Daten (Projekte, Segmente, Transkriptsätze, Wissen,
Termine …) mit **Volltextsuche**, **Migrationen** und **Verschlüsselung at rest**.

### Anforderungen
- Relationales Modell mit Fremdschlüsseln und Transaktionen.
- Volltextsuche (Briefing: globale Suche über Transkripte/Kapitel/Sprecher).
- Verschlüsselung at rest (Privacy-First).
- Vektorsuche für RAG im selben Speicher wünschenswert (Entscheidung 8).
- Langfristige Wartbarkeit / aktive Pflege.

### Optionen

| Kriterium | Drift (SQLite) | Isar | Hive | Rohes SQLite (sqflite) |
|-----------|----------------|------|------|------------------------|
| Relational + FK + Transaktionen | ✅ | ⚠️ NoSQL-artig | ❌ Key-Value | ✅ |
| Volltextsuche | ✅ FTS5 | ⚠️ eigener Index | ❌ | ✅ FTS5 (manuell) |
| Verschlüsselung | ✅ SQLCipher | ⚠️ integriert, aber… | ⚠️ AES, limitiert | ✅ SQLCipher |
| Migrationen | ✅ typisiert, versioniert | ⚠️ | ⚠️ | ⚠️ manuell |
| Vektorsuche integrierbar | ✅ sqlite-vec | ❌ | ❌ | ✅ sqlite-vec |
| Typsicherheit (Dart) | ✅ generiert | ✅ | ⚠️ | ❌ roh |
| Wartungsstatus | ✅ aktiv | ⚠️ zuletzt unsicher | ⚠️ Legacy | ✅ (SQLite selbst) |

### Vor-/Nachteile
- **Drift+:** relationaler SQLite-Unterbau mit generierter Typsicherheit, FTS5,
  sauberen Migrationen, SQLCipher-Verschlüsselung und der Möglichkeit, **sqlite-vec**
  für Vektoren in **derselben verschlüsselten Datei** zu betreiben — ein Speicher für
  Struktur + Volltext + Vektoren.
- **Isar−:** früher beliebt, aber Pflege/Weiterentwicklung zuletzt unsicher; für ein
  langlebiges Projekt ein Risiko (Priorität „Wartbarkeit“).
- **Hive−:** reiner Key-Value-Store, für dieses relationale Modell ungeeignet.
- **Rohes SQLite−:** funktioniert, aber ohne Typsicherheit/Migrationskomfort mehr
  Fehlerquellen; Drift kapselt genau das.

### Empfehlung — **Drift (SQLite) + FTS5 + SQLCipher + sqlite-vec** ✅ (bestätigt)
### Begründung
Ein einziger, verschlüsselter SQLite-Store deckt relationale Daten, Volltext- **und**
Vektorsuche ab — minimale Infrastruktur, maximale Datenschutz-Kontrolle, aktiv
gepflegt. Isar wird wegen Wartungsrisiko **abgelehnt**. Konfidenz: **hoch.**

---

## Entscheidung 6 — Ausführungsmodell der KI (Desktop-Sidecar vs. FFI)

### Problem
Wie werden die rechenintensiven KI-Schritte ausgeführt? Das ML-Ökosystem
(faster-whisper/CTranslate2, Diarization, OCR) ist Python-zentriert — Flutter ist Dart.

### Anforderungen
- Zugriff auf das reife Python-ML-Ökosystem auf dem Desktop (GPU-Performance).
- Volle Funktion auf Mobile **ohne** Python.
- Datenschutz: kein Netz nach außen, klare Prozessgrenzen.

### Optionen & Bewertung
| Ansatz | Desktop | Mobile | Ökosystem-Zugang | Bewertung |
|--------|---------|--------|------------------|-----------|
| Python + FastAPI Sidecar (loopback) | ✅ | ❌ nicht tragbar | ✅✅ voll | Ideal für Desktop |
| Reines Dart/FFI (whisper.cpp/llama.cpp) | ✅ | ✅ | ⚠️ nur C/C++-Libs | Ideal für Mobile, universeller Fallback |
| Node-Sidecar | ⚠️ | ❌ | ❌ ML dünn | Verworfen |

### ⚠️ Empfehlung: bewusst **asymmetrisches** Modell (zentrale Architektur­aussage)
- **Desktop (Windows/Linux):** ein **gebündelter Python-Sidecar** (mit PyInstaller/
  vergleichbar verpackt), der eine **lokale Loopback-API** bereitstellt. Er nutzt
  faster-whisper (GPU), Diarization (z. B. pyannote), OCR und schwere Extraction.
- **Mobile (Android/iOS):** **kein Sidecar** — whisper.cpp + llama.cpp + ONNX Runtime
  direkt über `dart:ffi` als native Bibliotheken; kleinere Modelle (Entscheidung 3/4).
- **Universeller Fallback:** die FFI-Pfade funktionieren auch auf dem Desktop, falls
  der Sidecar fehlt/deaktiviert ist (Degradation, Kap. 09).

### Sicherheits-/Prozessregeln für den Sidecar
- Bindet **ausschließlich an `127.0.0.1`** (nie an externe Interfaces).
- **Token-authentifiziert** (zufälliges, prozesslokales Secret) gegen lokale
  Fremdzugriffe; Lifecycle an die App gekoppelt (Start/Stop, Health-Check).
- Kommunikation lokal (HTTP/JSON oder gRPC); keine Nutzdaten verlassen das Gerät.

### Begründung
Der Sidecar erschließt das überlegene Desktop-Ökosystem (GPU-Speed, Diarization/OCR),
während FFI die volle Offline-Funktion auf Mobile garantiert — beides ohne Cloud.
Konfidenz: **hoch** (dies ist die folgenreichste Architekturentscheidung).

---

## Entscheidung 7 — Synchronisation (optional)

### Problem
Optionale Mehrgeräte-Synchronisation, ohne Privacy-First oder „Cloud nie
Voraussetzung“ zu verletzen.

### Anforderungen
- Standardmäßig **rein lokal**; Sync komplett optional und abschaltbar.
- **Ende-zu-Ende-Verschlüsselung**; der Sync-Anbieter sieht nie Klartext.
- Nutzer behält Datenhoheit (eigene Infrastruktur bevorzugt).

### Optionen

| Option | Datenhoheit | E2E möglich | Selbst-hostbar | Konflikt-/App-Semantik | Bewertung |
|--------|-------------|-------------|----------------|------------------------|-----------|
| **Nextcloud / WebDAV** | ✅✅ eigener Server | ✅ (client-seitig) | ✅ | ⚠️ datei-basiert | **Primärziel** |
| Syncthing | ✅✅ P2P, kein Server | ✅ (by design) | ✅ | ⚠️ nur Dateiebene | Als Ordner-Sync abgedeckt |
| Appwrite | ✅ self-host | ✅ (client-seitig) | ✅ | ✅ reich | Späterer BaaS-Layer |
| Supabase | ⚠️ meist Cloud | ✅ (client-seitig) | ✅ (self-host) | ✅ | Nur self-hosted vertretbar |
| Firebase | ❌ Google-Cloud | ⚠️ | ❌ | ✅ | **Abgelehnt** (Privacy-First) |

### ⚠️ Empfehlung: **Sync als abstrakte, optionale Schicht** — Default dateibasiert
Die Briefing-Struktur „**ein Projekt = ein Ordner**“ (audio/, transcript/, summary/…)
ist bereits das ideale Sync-Substrat. Daraus folgt:
- **Standard-Sync = Ordner-Sync**: Der Projektordner liegt in einem vom Nutzer
  gewählten, ohnehin synchronisierten Verzeichnis (Nextcloud/WebDAV **oder**
  Syncthing **oder** beliebiger Sync-Ordner). EchoNote schreibt nur Dateien.
- **Client-seitige E2E-Verschlüsselung** der Nutzdaten, sodass der Anbieter nur
  Chiffrat sieht (Details Kap. 08/10).
- **Keine Kopplung an ein bestimmtes BaaS.** Ein optionaler Appwrite-/Supabase-
  Backend-Layer (self-hostable) für echte Team-/Live-Sync kann **später** ergänzt
  werden, hinter derselben Sync-Abstraktion.
- **Firebase abgelehnt** (Daten bei Google, mit Privacy-First unvereinbar).

### Begründung
Die dateibasierte Strategie erfüllt „lokal-first + optional + E2E + Datenhoheit“ mit
minimaler Kopplung und nutzt die vorhandene Projektstruktur. Konfidenz: **hoch** für
die Schichtung; die spätere BaaS-Wahl bleibt bewusst offen.

---

## Entscheidung 8 — Embedding-Modell & Vektorspeicher (RAG)

### Problem
Der Chat mit Vorlesungen (RAG) muss **quellenbasiert** antworten (Kapitel +
Zeitstempel) und darf nichts erfinden. Das erfordert semantische Suche über die
Transkripte — lokal.

### Anforderungen
- Lokales, mehrsprachiges **Embedding-Modell**, portabel (auch Mobile, ohne Python).
- **Vektorspeicher**, der zu Entscheidung 5 passt (möglichst dieselbe DB).
- **Hybride Suche** (Volltext + Vektor) für Robustheit und Zitierbarkeit.

### Optionen — Embedding-Modell
| Modell | Mehrsprachig | Größe | Runtime | Bewertung |
|--------|--------------|-------|---------|-----------|
| **bge-m3 / multilingual-e5-small** | ✅✅ | klein–mittel | ONNX Runtime | **Empfohlen** |
| llama.cpp-Embeddings (GGUF) | ✅ | modellabhängig | llama.cpp | Fallback (Kern schon vorhanden) |
| OpenAI/Cohere-Embeddings | ✅ | – | Cloud | ❌ Privacy-First |

### Optionen — Vektorspeicher
| Store | Persistenz | Infra | Verschlüsselung | Passt zu Drift/SQLite | Bewertung |
|-------|------------|-------|-----------------|-----------------------|-----------|
| **sqlite-vec** | ✅ in SQLite | ✅ keine extra | ✅ via SQLCipher | ✅✅ selbe Datei | **Empfohlen** |
| FAISS | ⚠️ separat | ⚠️ C++-Index | ⚠️ selbst | ❌ getrennt | Nur bei sehr großen Korpora |
| Objectbox (Vektoren) | ✅ | ⚠️ zweite DB | ⚠️ | ❌ | Verworfen (zweiter Store) |

### Empfehlung
**Embeddings via ONNX Runtime (bge-m3 / multilingual-e5) + Vektorspeicher sqlite-vec**
in derselben verschlüsselten Drift/SQLite-Datei; **hybride Retrieval** (FTS5-BM25 +
Vektor-Similarity), Antworten strikt mit Quellenangabe (Kapitel + `HH:MM:SS`).

### Begründung
Ein einziger, verschlüsselter Store für Struktur, Volltext und Vektoren minimiert
Infrastruktur und hält alle Daten lokal; ONNX-Embeddings laufen ohne Python auch auf
Mobile. Hybridsuche erhöht Trefferqualität und stützt die Anti-Halluzinations-Regel
(nur belegbare Passagen). Konfidenz: **hoch.**

---

## Entscheidungsmatrix (Zusammenfassung)

| # | Entscheidung | Empfehlung | Konfidenz | Haupt-Trade-off / Abweichung |
|---|--------------|------------|-----------|------------------------------|
| 1 | Frontend | **Flutter** | Hoch | RN scheitert an Linux-Desktop |
| 2 | Audioformat | **Opus** (16 kHz mono, 24–32 kbps, 5-min-Segmente) | Hoch | Crash-Sicherheit über Segment-Finalisierung + Ringpuffer (Präzisierung) |
| 3 | Transkription | **faster-whisper (Desktop-GPU) + whisper.cpp (Mobile/CPU)** | Hoch | Zweigleisig statt einer Engine; Cloud nur opt-in |
| 4 | LLM-Runtime | **llama.cpp/GGUF** + ONNX für Hilfsmodelle | Hoch | Ollama nur optional, nicht als Abhängigkeit |
| 5 | Datenbank | **Drift + FTS5 + SQLCipher + sqlite-vec** | Hoch | Isar wegen Wartungsrisiko abgelehnt |
| 6 | KI-Ausführung | **Desktop: Python-Sidecar (loopback) / Mobile: FFI** | Hoch | Bewusst asymmetrisch; folgenreichste Entscheidung |
| 7 | Sync | **Optionale Schicht, Default dateibasiert (Nextcloud/WebDAV/Syncthing) + E2E** | Hoch (Schichtung) | Firebase abgelehnt; konkretes BaaS bewusst offen |
| 8 | RAG-Stack | **ONNX-Embeddings (bge-m3/e5) + sqlite-vec, Hybridsuche** | Hoch | Ein Store statt separater Vektor-DB |

---

## Konsequenzen für Schritt A (Ausblick)
- Die **asymmetrische KI-Architektur** (Entscheidung 6) prägt Kap. 02
  (Gesamtarchitektur), 06 (API/Sidecar), 09 (Offline/Degradation).
- **Ein verschlüsselter SQLite-Store** (5+8) prägt Kap. 05 (Datenmodell) und 08
  (Sicherheit).
- **Zweigleisige Transkription** (3) prägt Kap. 11 (KI-Pipeline) und 18 (Performance).
- **Dateibasierter Sync** (7) prägt Kap. 10 und stützt die Projekt-als-Ordner-Struktur
  aus dem Briefing.

> **Nächster Schritt:** Bitte diese acht Entscheidungen prüfen und freigeben (oder
> gezielt einzelne zur Überarbeitung markieren). Nach Freigabe erstelle ich Schritt A
> (Kapitel 01–20) auf dieser Basis.


---

# 01 — Executive Summary (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Produktvision (unverändert)
EchoNote ist eine lokale, datenschutzorientierte KI-Wissensplattform, die Audioaufnahmen
in nachvollziehbares, durchsuchbares Wissen verwandelt. Langfristiges Ziel: verkaufbares
Produkt. Kurzfristig **personal-first** (ein Nutzer, dann Freundin, dann Kind).

## Was v1 liefert
> **„Vorlesung aufnehmen → lokal transkribieren (mit Zeitstempeln + Confidence) →
> unsichere Stellen markieren statt erfinden → volltextsuchen + per Klick zur Audiostelle
> springen → eine belegte Zusammenfassung → lokal speichern, als MD/JSON exportieren oder
> Projekt sicher löschen."**

Alles **offline**, auf **Linux-Desktop**, und **akzeptabel auf dem FLOOR-Profil**
(16 GB RAM, CPU-only). Der Kernnutzen ist Lernen aus eigenen Vorlesungen.

## Drei nicht verhandelbare Prinzipien
1. **Keine Halluzinationen** — Ausgaben nur aus tatsächlichem Transkript; Unsicheres als
   `[Unklare Passage HH:MM:SS]` markieren, nie erfinden.
2. **Privacy-First** — Daten bleiben lokal; kein automatischer Upload.
3. **Offline-First** — alle v1-Funktionen ohne Internet.

## Wichtigste technische Festlegungen für v1
Aus Schritt B, präzisiert durch die Phase-1-Spikes:

| Bereich | v1-Entscheidung | Quelle |
|---------|-----------------|--------|
| Frontend | **Flutter** (Linux-Desktop), `dart:ffi` | B-1 |
| Audio | **Opus** 16 kHz mono, 24–32 kbps, 5-min-Segmente, crash-sicher | B-2 |
| Transkription | **whisper.cpp `large-v3-turbo`** auf CPU (FLOOR) | B-3, Spike B |
| Zusammenfassung | **llama.cpp, 7B-Klasse GGUF** (Qwen2.5-7B-Q4), eine Stufe | B-4, Spike A |
| KI-Ausführung | **sidecar-frei** — native Engines direkt via FFI/Subprozess | B-6, Spike C |
| Modell-Lifecycle | **sequenzielles Laden** (Whisper ↔ LLM nie koresident) | Spike A/B |
| Datenbank | **Plain SQLite (Drift) + FTS5** — *ohne* Verschlüsselung in v1 | B-5, Scope |
| Suche | FTS5-Volltext | B-5 |
| Export | Markdown + JSON; sicheres Projekt-Löschen | Scope |

## Architektur in einem Satz (v1)
Eine **einzelne Flutter-Anwendung** über einer schlanken **Clean-Architecture**-Schichtung,
die die **nativen Engines whisper.cpp und llama.cpp direkt** (FFI/Subprozess, CPU-only)
ansteuert, ihre Modelle **sequenziell** lädt und alle Daten in **einer Plain-SQLite-Datei**
(+ Projekt-Ordner für Audio/Export) hält — **kein Python-Sidecar, keine Cloud**.

## Durch Spikes bestätigt (kurz)
- **7B-LLM fasst treu zusammen und wahrt Unsicherheit** (3B halluziniert → raus).
- **`large-v3-turbo` transkribiert deutsches Fachvokabular gut**, `small` verstümmelt +
  schleift → nur Notfall-Fallback. Beide auf CPU **schneller als Echtzeit**.
- **Sidecar-Mechanik funktioniert**, ist aber für v1 auf CPU **nicht nötig** → entfällt.
- **RAM zwingt zu sequenziellem Laden** (7B ~7,9 GB + Whisper ~2 GB > sicheres 16-GB-Budget).

## Bewusst verschoben (nicht in v1)
- **v1.1:** Verschlüsselung at rest (SQLCipher) + Schlüsselverwaltung — als *erstes*
  Folge-Ticket.
- **v2:** mehrstufige Zusammenfassung, RAG-Chat, Karteikarten/Quiz, Knowledge Extraction,
  Kalender, Diarization, Kapitel, OCR, PDF/DOCX-Export, **Python-Sidecar + GPU-faster-whisper**.
- **Später:** Mobile, Windows/Packaging, Sync/Cloud, Team, Web, REST/CLI/MCP.

## Verweise
Vollständiger Scope: `00-MVP-SCOPE.md` · Technologiebegründungen: `B-technologieentscheidungen.md`
· Validierung: `spikes/PHASE-1-SUMMARY.md`, `REPORT-A/B/C-*.md`.


---

# 02 — Technische Gesamtarchitektur (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Leitidee: Clean Architecture, aber v1-schlank
Abhängigkeiten zeigen **immer nach innen** (Richtung Domain). Der fachliche Kern
(`domain`) bleibt framework- und infrastrukturfrei, damit austauschbare Technik
(Modelle, später Sidecar/GPU) die Fachlogik nicht berührt. In v1 wird die Schichtung
bewusst **minimal** gehalten — nur so viel Struktur, wie der Kernloop braucht.

## Schichtenmodell (v1)
```
┌───────────────────────────────────────────────┐
│ Presentation (Flutter UI, Linux-Desktop)       │  Aufnahme-Ansicht, Transkript+Sprung,
│                                                │  Suche, Zusammenfassung, Export/Löschen
├───────────────────────────────────────────────┤
│ Application (Use-Cases / Pipeline)             │  Aufnahme steuern, Transkriptions-Queue,
│                                                │  Summary anstoßen, Modell-Lifecycle
├───────────────────────────────────────────────┤
│ Domain (rein Dart)                             │  Entitäten, Interfaces, Policies
│                                                │  (Confidence-Schwellen, Anti-Halluzination)
├───────────────────────────────────────────────┤
│ Data (Repository-Impl.)                        │  DTO↔Domain, DAOs
├──────────────┬───────────────┬─────────────────┤
│ Plain SQLite │ AiEngine      │ Project/File-    │
│ (Drift+FTS5) │ (nativ,       │ Store           │
│              │  FFI/Subproz.)│ (Projekt=Ordner)│
├──────────────┴───────────────┴─────────────────┤
│ Native Engines: whisper.cpp · llama.cpp         │  CPU-only, sequenziell geladen
└─────────────────────────────────────────────────┘
```

### Begründung je Schicht (v1)
| Schicht | Verantwortung | Warum getrennt |
|---------|---------------|----------------|
| Presentation | Darstellung, Interaktion, State (Riverpod) | volatilste Schicht, keine Fachregeln |
| Application | Ablauf-Orchestrierung, Transaktions-/Queue-Grenzen, Modell-Lifecycle | ein Ort für Pipelines |
| Domain | Fachmodell + Regeln (Confidence, Markierung) | stabil, voll testbar, framework-frei |
| Data | Repository-Impl., Mapping | kapselt SQLite/Engines/Dateien |
| Native Engines | Transkription + Zusammenfassung | austauschbar hinter `AiEngine`-Interface |

## Prozess-Sicht: **sidecar-frei** (die zentrale v1-Vereinfachung)
v1 ist ein **einzelner Prozess**: die Flutter-App treibt die nativen Engines direkt an.
```
┌───────────────────────────────────────────────────────────┐
│ Flutter-App (ein Prozess, Linux-Desktop)                   │
│   UI · Application · Domain · Data · Drift/SQLite(FTS5)     │
│                        │                                   │
│                 AiEngine (Interface)                       │
│                        │  FFI / Subprozess                 │
│                        ▼                                   │
│      whisper.cpp (large-v3-turbo)   llama.cpp (7B GGUF)    │  CPU-only,
│      ── sequenziell geladen (nie gleichzeitig) ──          │  -ngl 0
└───────────────────────────────────────────────────────────┘
                    kein Python · kein Netz · keine Cloud
```

**Warum kein Sidecar in v1:** Spike C hat die Sidecar-Mechanik (Loopback-Bindung,
Token-Auth, Prozess-Orchestrierung) zwar bestätigt, doch Spike A/B haben gezeigt, dass die
nativen Engines den v1-Kernloop auf dem CPU-FLOOR bereits treu und schnell genug erledigen —
damit entfällt der Python-Sidecar (und das Python-Bundling) für v1; er kehrt erst in v2
zurück, wenn seine Rechtfertigung greift (GPU-faster-whisper, Diarization, OCR).

## Die `AiEngine`-Abstraktion (zukunftssicher, ohne v1 zu belasten)
Die Application-Schicht kennt nur ein Interface:
```
abstract interface class AiEngine {
  Stream<TranscriptSentence> transcribe(TranscribeRequest req);
  Future<Summary> summarize(SummarizeRequest req);
}
```
- **v1-Implementierung:** `NativeAiEngine` (whisper.cpp/llama.cpp via FFI bzw. Subprozess).
- **v2-Implementierung (später):** `SidecarAiEngine` (GPU/Python) — **slottet hinter
  demselben Interface ein**, ohne UI/Domain zu ändern. Das ist die einzige Vorleistung,
  die v1 für die spätere Asymmetrie erbringt.

## Modell-Lifecycle: **sequenzielles Laden** (v1-Pflicht aus Spike A/B)
Auf dem 16-GB-FLOOR dürfen Whisper (~2 GB) und der 7B-Summarizer (~7,9 GB) **nicht
gleichzeitig** resident sein. Der `ModelManager` erzwingt:
```
Whisper laden → alle Segmente transkribieren → Whisper ENTLADEN
             → LLM laden → zusammenfassen → LLM entladen
```
Das entspricht ohnehin dem natürlichen Ablauf („erst aufnehmen, dann transkribieren, dann
zusammenfassen") und ist damit keine künstliche Einschränkung, sondern die passende Form.

## Nebenläufigkeit & Entkopplung
- **Aufnahme** läuft in einem dedizierten, hochpriorisierten nativen Pfad, **entkoppelt**
  von der Transkription (asynchrone, persistente Queue). Ein Absturz der Transkription
  gefährdet nie die laufende Aufnahme (Details Kap. 13).
- Schwere Dart-Arbeit in **Isolates**; UI-Thread bleibt frei.
- Engine-Aufrufe sind CPU-lastig, aber async — die UI zeigt Fortschritt/Streaming an.

## State-Management & DI
- **State:** Riverpod (kompilezeit-sicher, testbar, gut für async Pipelines).
- **DI:** Riverpod-Provider; Engines/Repositories werden als **Interfaces** injiziert →
  Austauschbarkeit (Modelle, später Sidecar) und Mockbarkeit in Tests.


---

# 03 — Komponentenübersicht (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

v1 besteht aus wenigen, klar umrissenen Komponenten hinter Domain-Interfaces. Jede ist
austauschbar; keine enthält Features außerhalb des v1-Scopes.

## Audio-Engine
- **Aufgabe:** Mikrofon-Capture → Opus-Encoding → segmentierte, crash-sichere Speicherung
  (auch mehrstündig).
- **Pipeline:** Mikrofon → PCM (16 kHz mono) → **VAD-Gating** → Opus-Encoder →
  Segment `part_NNN.opus` (5 min) → `fsync` + Finalisierung.
- **Robustheit:** PCM-Ringpuffer für das offene Segment; Recovery nach Absturz (Kap. 13).
- **Schnittstelle:** `RecordingController` (start/pause/resume/stop, Status-Stream).
- **v1-Reduktion:** VAD-Gating ja (nötig gegen Halluzination); **Noise Reduction /
  Loudness-Normalisierung: nicht in v1**.

## Transcription-Engine
- **Aufgabe:** Segmente → Transkriptsätze mit `text, start_ms, end_ms, confidence,
  audio_ref`; anschließend zeitrichtiger Merge zum Gesamttranskript.
- **Backend (v1):** **whisper.cpp `large-v3-turbo`**, CPU-only, `-l de` (Spike B).
- **Anti-Halluzinations-Guardrails (Pflicht):** VAD-Gate vorgeschaltet,
  `no_speech`-/Logprob-Schwellen, **Wiederholungs-Schleifen-Behandlung** (die
  small-Schleife aus Spike B zeigt die Notwendigkeit).
- **Schnittstelle:** `AiEngine.transcribe(...) → Stream<TranscriptSentence>`.

## Quality-Engine (v1-Grundset)
- **Aufgabe:** Confidence aggregieren; Sätze unter Schwelle als `is_uncertain` markieren →
  Anzeige als `[Unklare Passage HH:MM:SS]`.
- **v1-Reduktion:** nur Confidence-basierte Markierung. **Erweiterte Marker** (Fachbegriffe,
  Zahlen, Formeln, mehrere Sprecher …) sind **v2**.
- **Regel:** Downstream (Zusammenfassung) behandelt unsichere Passagen nicht als Fakt.

## Summary-Engine
- **Aufgabe:** eine transkriptbasierte Zusammenfassung (eine Stufe), **treu** und mit
  **erhaltener Unsicherheit** (kein Erfinden).
- **Backend (v1):** **llama.cpp, 7B-Klasse GGUF** (Qwen2.5-7B-Q4), CPU-only,
  strenger System-Prompt + `temp 0` (Spike A: reicht für Treue).
- **Schnittstelle:** `AiEngine.summarize(...) → Summary`.
- **v1-Reduktion:** genau **eine** Stufe. Mehrstufig (Kurz/Mittel/…/Prüfung) ist **v2**.

## Persistenz & Suche
- **Aufgabe:** strukturierte Daten + Volltextindex in **einer Plain-SQLite-Datei**
  (Drift + FTS5). *Ohne* Verschlüsselung in v1 (SQLCipher = v1.1).
- **Suche:** FTS5-Volltext über Transkriptsätze; Treffer → Sprung zur Audiostelle.
- **Schnittstelle:** `ProjectRepository`, `TranscriptRepository`.
- **v1-Reduktion:** **kein sqlite-vec / keine Vektorsuche** (gehört zu RAG = v2).

## Export- & Lösch-Funktion
- **Aufgabe:** Export als **Markdown + JSON**; **sicheres Löschen** eines Projekts
  (DB-Datensätze + Projekt-Ordner).
- **v1-Reduktion:** **kein PDF/DOCX/HTML** (v2).

## Model-Manager
- **Aufgabe:** einfache Hardware-Erkennung; **sequenzielles Laden/Entladen** der Modelle
  (Whisper ↔ LLM nie koresident, Spike A/B); Pfad-/Integritätsprüfung.
- **Schnittstelle:** `ModelManager` (load/unload, aktives Modell).
- **v1-Reduktion:** feste v1-Modelle; komfortable Download-/Auswahl-**UI** ist v2.

## Zusammenspiel (v1)
```
Audio-Engine → [Segmente in Queue]
   → ModelManager: Whisper laden → Transcription-Engine → Quality-Engine (Markierung)
   → Persistenz (SQLite + FTS5-Index)
   → ModelManager: Whisper entladen → LLM laden → Summary-Engine → summary.md
Transkript+Suche → UI (Sprung zur Audiostelle) · Export (MD/JSON) / sicheres Löschen
```

## Ausdrücklich NICHT in v1 (nur zur Klarheit)
Kein RAG-/Chat, keine Karteikarten/Quiz, keine Knowledge-Extraction, kein Kalender,
keine Diarization, keine Kapitelerkennung, kein OCR, **kein Python-Sidecar**, kein Sync,
kein Mobile/Windows. Diese sind in `00-MVP-SCOPE.md` v2/später zugeordnet.


---

# 04 — Datenfluss (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## End-to-End-Überblick (v1)
```
Mikrofon
   │  PCM (16 kHz mono)
   ▼
VAD-Gating  (Sprache vs. Stille — Anti-Halluzination)
   ▼
Opus-Encoder ──▶ Segment part_NNN.opus (5 min, fsync, finalisiert) ──▶ Projektordner /audio
   │
   ▼
Transkriptions-Queue  (persistent, entkoppelt von der Aufnahme)
   │
   ▼   [ModelManager: Whisper large-v3-turbo geladen]
Transcription-Engine (whisper.cpp, CPU)
   │  Sätze: text, start_ms, end_ms, confidence, audio_ref
   ▼
Quality-Engine  (Confidence < Schwelle → is_uncertain → [Unklare Passage])
   ▼
Persistenz (Plain SQLite / Drift)  ──▶  FTS5-Index (Volltext über Sätze)
   │
   │   [ModelManager: Whisper ENTLADEN → LLM 7B geladen]
   ▼
Summary-Engine (llama.cpp, CPU)  ──▶ summary.md  (treu, Unsicherheit erhalten)
   │
   ▼
UI: Transkript + Sprung zur Audiostelle · Volltextsuche · Export (MD/JSON) / sicheres Löschen
```

## Wesentliche Eigenschaften
1. **Aufnahme entkoppelt.** Die Transkription liest fertige, `fsync`te Segmente aus einer
   persistenten Queue. Absturz der Transkription/Zusammenfassung gefährdet nie die Aufnahme.
2. **Sequenzielles Modell-Laden** (Spike A/B): Whisper und LLM sind nie gleichzeitig
   resident. Der natürliche Ablauf (erst alle Segmente transkribieren, dann zusammenfassen)
   macht das kostenlos möglich.
3. **Rückverfolgbarkeit durchgängig.** `audio_ref` (Segment + Offset) hängt an jedem Satz →
   Sprung zur Originalstelle jederzeit.
4. **Confidence propagiert.** Satz-Confidence steuert die Markierung und schützt die
   Zusammenfassung vor dem Behandeln unsicherer Passagen als Fakt.
5. **Nichts geht verloren.** Nicht transkribierte Segmente bleiben `pending` und werden auch
   nach App-Neustart nachgeholt.

## Zustände einer Aufnahme
```
idle → recording → (paused ⇄ recording) → stopping → finalizing → done
                         │                                   │
                         └── crash ──▶ recovering ───────────┘
```

## Zustände je Segment (Transkription)
```
pending → in_progress → transcribed → quality_checked → indexed
                    │
                    └── failed → retry(backoff) → (transcribed | dead_letter)
```

## Zeitpunkt der Zusammenfassung
Die Zusammenfassung ist ein **separater, nachgelagerter** Schritt (nach vollständiger
Transkription eines Projekts), damit das LLM erst geladen wird, wenn Whisper entladen ist.
Sie kann vom Nutzer angestoßen oder automatisch nach Abschluss der Transkription laufen.

## v1-Reduktionen (gegenüber Vollausbau)
- **Kein** Embedding-/Vektor-Schritt (RAG = v2), **keine** Knowledge-Extraction, **keine**
  Kapitel/Diarization, **kein** OCR-Zweig, **kein** Sync.
- Streaming: Transkriptsätze werden inkrementell in die DB geschrieben und in der UI
  angezeigt, sobald ein Segment fertig ist (nahezu live, aber async).


---

# 05 — Datenmodell (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Grundsatz (v1)
**Eine Plain-SQLite-Datei** (Drift, **ohne** SQLCipher in v1) hält strukturierte Daten +
FTS5-Volltextindex. Zusätzlich existiert je Projekt eine **Ordnerstruktur** für Audio und
Export. Die DB ist Quelle der Wahrheit für Struktur/Transkript; der Ordner für Audio/Exporte.

> Verschlüsselung (SQLCipher) + Schlüsselverwaltung sind **v1.1** — das Schema wird so
> gewählt, dass die spätere Umstellung nur die Datei-/Key-Ebene betrifft, nicht die Tabellen.
> **sqlite-vec/Vektoren** (RAG) sind **v2** und hier bewusst weggelassen.

## ER-Modell (v1, Textform)
```
Project 1───∞ Recording 1───∞ Segment
                   │
                   └──∞ TranscriptSentence
Recording 1───0..1 Summary
TranscriptSentence ─── FTS5-Index (Volltext)
```

## Entitäten (v1-Kernattribute)

### Project
`id, name, created_at, storage_path, default_language(=de), settings_json`

### Recording
`id, project_id, title, started_at, ended_at, duration_ms,
status(idle|recording|paused|stopping|finalizing|done|recovering),
sample_rate(16000), channels(1)`

### Segment
`id, recording_id, index, file_path(part_NNN.opus), start_ms, end_ms, byte_size, sha256,
finalized(bool), transcription_status(pending|in_progress|transcribed|quality_checked|indexed|failed|dead_letter)`

### TranscriptSentence  *(Kern der Nachvollziehbarkeit)*
`id, recording_id, segment_id, text, start_ms, end_ms, confidence(0..1),
audio_ref(segment_id + offset_ms), is_uncertain(bool),
source(engine, model, version), edited_by_user(bool)`

### Summary
`id, recording_id, level(v1: 'standard'), text, created_at,
model(z. B. qwen2.5-7b-q4), based_on_transcript_hash`

## Indizes & Suche
- **FTS5-Tabelle** über `TranscriptSentence.text` → BM25-Volltextsuche; Treffer trägt
  `audio_ref` → Sprung zur Audiostelle.
- B-Tree-Indizes auf Fremdschlüsseln, `Segment.transcription_status`, Zeitfeldern
  (`start_ms`) für schnelle Transkript-/Sprung-Navigation.

## Migrationen
- Drift-versioniert, typisiert, mit Test je Schema-Schritt. **v1.1** fügt Verschlüsselung
  hinzu (Datei-/Key-Ebene, keine Tabellenänderung). **v2** ergänzt Entitäten (siehe unten).

## Dateisystem-Projektstruktur (v1)
```
<Project>/
├── audio/         part_001.opus, part_002.opus, …
├── transcript/    transcript.json  (portable Serialisierung inkl. Zeitstempel+Confidence)
│                  transcript.md
├── summary/       summary.md
├── export/        generierte MD/JSON-Exporte
└── metadata.json  (Projekt-Manifest, referenziert DB-IDs)
```
`transcript.json` ist die verlustfreie, portable Fassung der DB-Inhalte eines Projekts
(Backup/Import), inklusive aller `audio_ref`- und `confidence`-Werte.

## Bewusst NICHT in v1 (erst v2 — hier nur zur Abgrenzung)
`Speaker`, `Chapter`, `KnowledgeObject`, `CalendarEvent`, `Task`, `Flashcard`, `QuizItem`,
`SyncState`, `EmbeddingVector`. Das v1-Schema ist so geschnitten, dass diese später additiv
ergänzt werden (neue Tabellen/Fremdschlüssel), ohne die v1-Kernentitäten umzubauen.


---

# 06 — Interne Schnittstellen (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

In v1 gibt es **keine Netzwerk-API und keinen Sidecar** — nur **interne Dart-Verträge**.
Die Application-Schicht spricht ausschließlich Interfaces an; konkrete Technik (native
Engines, SQLite, Dateien) liegt in den Implementierungen.

## Domain-Verträge (Dart)

```
// Aufnahme
abstract interface class RecordingController {
  Future<void> start(ProjectId p);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Stream<RecordingStatus> status();      // idle…done/recovering
}

// KI-Engine (v1: nativ; v2: Sidecar slottet hinter dasselbe Interface)
abstract interface class AiEngine {
  Stream<TranscriptSentence> transcribe(TranscribeRequest req);
  Future<Summary> summarize(SummarizeRequest req);
}

// Modell-Lifecycle (sequenzielles Laden, Spike A/B)
abstract interface class ModelManager {
  Future<void> load(ModelKind kind);     // whisper | llm
  Future<void> unload(ModelKind kind);
  ModelKind? get active;
}

// Persistenz / Suche / Export
abstract interface class ProjectRepository { … }
abstract interface class TranscriptRepository {
  Future<void> upsertSentences(List<TranscriptSentence> s);
  Stream<TranscriptSentence> watch(RecordingId r);
  Future<List<SearchHit>> search(String query);   // FTS5
}
abstract interface class Exporter {
  Future<File> exportMarkdown(ProjectId p);
  Future<File> exportJson(ProjectId p);
}
```

## v1-Implementierung: `NativeAiEngine`
- **Transkription:** treibt **whisper.cpp** (`large-v3-turbo`, CPU) an und liefert Sätze mit
  `start_ms/end_ms/confidence/audio_ref` **gestreamt**, sodass die UI früh anzeigt und der
  Store inkrementell schreibt.
- **Zusammenfassung:** treibt **llama.cpp** (7B-GGUF, CPU, strenger System-Prompt, `temp 0`)
  an und liefert eine `Summary`.
- **Anbindung:** bevorzugt **FFI** gegen die nativen Bibliotheken (whisper.cpp/llama.cpp);
  ein Subprozess-Aufruf der CLIs ist der einfachere Zwischenschritt. **Hinweis aus Spike C:**
  CLI-stdout-Scraping ist unsauber (Banner im Output) → für v1-Produktion **FFI/Library**
  statt CLI-Parsing anstreben.
- **Lifecycle:** nutzt `ModelManager`, um vor der Zusammenfassung Whisper zu entladen und
  das LLM zu laden (nie koresident).

## Request-/Response-Formen (Kurz)
```
TranscribeRequest { segmentPath, language='de', model, vad=true }
TranscriptSentence { text, startMs, endMs, confidence, audioRef, isUncertain }
SummarizeRequest  { recordingId, level='standard' }
Summary           { text, model, basedOnTranscriptHash }
SearchHit         { sentenceId, recordingId, snippet, audioRef, score }
```

## Fehler- und Statusmodell (einheitlich)
- Domain nutzt `Result<T, AppError>`; `AppError { code, userMessage, retryable, details }`.
- Stabile, maschinenlesbare Codes, z. B. `MODEL_NOT_LOADED`, `DECODE_FAILED`,
  `LOW_RESOURCES`, `RECORDING_RECOVERED`.
- `retryable` steuert Retry/Backoff der Application-Schicht (Kap. 13); technische `details`
  nur ins Log, nie in die UI.

## Was v1 bewusst NICHT hat
- **Keine lokale Loopback-HTTP-API / kein Token-Auth** — das ist Teil des **Sidecars (v2)**.
  Die Mechanik ist in Spike C validiert und wartet hinter der `AiEngine`-Abstraktion.
- **Keine externe REST-/CLI-/MCP-API** (später, Kap. 19).
- Keine RAG-/Chat-/Embedding-Endpunkte (v2).


---

# 08 — Sicherheitskonzept (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## v1-Schutzhaltung: Offline + Lokal als primärer Datenschutz
In v1 ergibt sich Datenschutz vor allem daraus, dass **nichts das Gerät verlässt**:
keine Cloud, kein Upload, kein Sidecar, kein Netz im Betrieb. Der einzige Netzvorgang ist
der **einmalige, nutzerbestätigte Modell-Download** (Größe + Quelle anzeigen, SHA-256
prüfen). Für einen Einzelnutzer auf dem eigenen Linux-Rechner ist das die pragmatische
Datenschutz-Basislinie.

## Berechtigungen (Minimalprinzip)
- **Mikrofon:** nur während der Aufnahme; klarer Aufnahmeindikator.
- **Dateisystem:** nur der vom Nutzer gewählte Speicher-/Projektordner.
- **Netzwerk:** nur für den bestätigten Modell-Download; sonst keine ausgehenden Verbindungen.

## Verschlüsselung at rest — **v1.1 (erstes Folge-Ticket)**
v1 speichert **Plain-SQLite** (unverschlüsselt), damit der Kernloop nicht durch orthogonale
Krypto-Klempnerei blockiert wird. **Direkt danach (v1.1):**
- **SQLCipher** (AES-256) für die gesamte DB.
- **Schlüsselverwaltung** über **libsecret** (Linux Secret Service); optionaler App-Passcode
  via Argon2id.
- Das v1-Schema ist so gewählt, dass die Umstellung nur die Datei-/Key-Ebene betrifft.

Bis dahin schützt die Aufnahme-/Transkriptdaten die **Geräte-/Dateisystemverschlüsselung**
des Nutzers (übliche Full-Disk-Encryption).

## Sicheres Löschen
Ein Projekt löschen entfernt **DB-Datensätze + Projekt-Ordner** (Audio/Export). Ab v1.1
(mit Verschlüsselung) kommt Krypto-Shredding des Projekt-Schlüssels hinzu, sodass
verschlüsselte Restkopien wertlos werden.

## DSGVO-Grundlagen (v1)
- **Datensparsamkeit/Lokalität:** Verarbeitung ausschließlich lokal.
- **Portabilität:** vollständiger Export als **MD/JSON**.
- **Löschung:** sicheres Projekt-Löschen (s. o.).

## Bewusst NICHT in v1
- E2E-Sync-Verschlüsselung (kein Sync in v1) → mit Sync „später".
- Sidecar-Härtung (Loopback/Token) → mit Sidecar in v2 (Mechanik in Spike C validiert).
- Vollständiges DSGVO-/AV-Konzept (Cloud/Team) → „später", nur bei Produkt/Cloud relevant.


---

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


---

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
3. **VAD-Gating vor der Transkription** — verhindert Whisper-Erfindungen auf Stille/Rauschen.
4. **Wiederholungs-/`no_speech`-Behandlung in der ASR** — Spike B zeigte beim `small`-Modell
   eine Wiederholungsschleife; v1 nutzt `no_speech`-/Logprob-Schwellen und
   Repetition-Detection, um solche Schleifen zu unterdrücken/markieren.
5. **Faithful-Summary-Setup:** strenger System-Prompt + `temp 0` (in Spike A ausreichend,
   um Unsicherheit zu wahren). Eine separate belegbasierte Verifikationsschicht ist v1
   **nicht** zwingend (vorgemerkt für v2).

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


---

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


---

# 13 — Fehlerbehandlung (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Grundhaltung
**Zuverlässigkeit** ist zweithöchste Priorität. Keine Aktion darf Daten verlieren; die
Aufnahme ist der am stärksten geschützte Pfad. Fehler werden erkannt, isoliert, geloggt
(Kap. 14) und — wo möglich — automatisch behoben, sonst klar kommuniziert.

## 1) Aufnahme (kritischster Pfad)
- **Kontinuierliches Schreiben:** Segmente werden fortlaufend `fsync`t und finalisiert;
  fertige Segmente sind unveränderlich.
- **PCM-Ringpuffer** für das offene Segment → nach Absturz daraus rekonstruierbar.
- **Crash-Recovery beim Start:** unterbrochene Aufnahme (`status=recording` ohne sauberes
  Ende) erkennen → letztes Segment reparieren/abschließen → Aufnahme **wiederaufnehmbar**.
- **Maximaler Verlust:** wenige Sekunden, nie ein ganzes Segment.
- **Wenig Speicher:** Warnung + optional automatischer, sauberer Stopp statt hartem Abbruch.

## 2) Transkription
- Segment-Status: `pending → in_progress → transcribed → …`; bei Fehler
  `failed → retry(backoff) → (transcribed | dead_letter)`.
- **Idempotenz:** erneute Transkription eines Segments überschreibt dessen Sätze
  deterministisch (kein Duplikat).
- **Isolierung:** ein fehlerhaftes Segment blockiert die übrigen nicht; die Queue läuft weiter.
- **ASR-Guardrails** (Kap. 12): Wiederholungsschleifen werden abgeschnitten und markiert,
  nicht als gültiger Text gespeichert.

## 3) Modell-Lifecycle & Ressourcen (v1-spezifisch)
- **Modell-Ladefehler / OOM:** `ModelManager` fällt auf kleineres Modell zurück (Whisper
  `small` mit Warnung; Summary ggf. vertagen) statt Absturz (Kap. 09).
- **Sequenzielles Laden:** schlägt das Entladen/Laden fehl, wird der Schritt zurückgestellt
  und erneut versucht; nie beide großen Modelle erzwingen.

## 4) Datenbank
- Transaktionen um zusammengehörige Schreibvorgänge; **WAL-Modus** für Robustheit.
- **Migrations-Sicherheit:** Backup der DB-Datei vor jeder Migration; getestete Schritte.

## Einheitliches Fehlermodell
- `Result<T, AppError>`; `AppError { code, userMessage, retryable, details }`.
- Retry-Policy: exponentielles Backoff mit Obergrenze; nach Erschöpfung `dead_letter`
  + sichtbarer, umsetzbarer Hinweis.
- Nutzermeldungen sind fachlich und knapp („Segment 42 konnte nicht transkribiert werden —
  erneut versuchen?"); nie ein Stacktrace in der UI, nie stiller Datenverlust.

## In v1 nicht relevant
Keine Sync-Fehler (kein Sync), keine Sidecar-Health/-Neustarts (kein Sidecar) — beides
kehrt mit den jeweiligen Features (später/v2) zurück.


---

# 15 — Projektstruktur (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Monorepo — aber v1-schlank
Ein Monorepo hält die App und die geteilten Dart-Packages in einem versionierten Ganzen
(atomare Änderungen, eine CI, geteilte Domain-Typen). In v1 wird nur der **Teil angelegt,
den der Kernloop braucht** — kein Sidecar-Backend, keine Sync-/OCR-Packages.

## Struktur (v1)
```
echonote/
├── apps/
│   └── desktop/                # Flutter (Linux) — einzige v1-App, CPU-only
│
├── packages/
│   ├── common/                 # Result/Error, Value Objects, Logging-Contracts
│   ├── domain/                 # Entitäten, Interfaces, Policies (Anti-Halluzination) — framework-frei
│   ├── database/               # Drift + FTS5 (Plain SQLite) — Repos, Migrationen
│   ├── audio_engine/           # Capture, VAD, Opus, Segmentierung, Recovery
│   ├── transcription/          # whisper.cpp-Anbindung (FFI/Subprozess), Merge
│   ├── ai_engine/              # NativeAiEngine (llama.cpp), Summary; AiEngine-Impl.
│   ├── model_manager/          # Hardware-Erkennung, sequenzielles Laden/Entladen, Integrität
│   ├── export/                 # Markdown/JSON, sicheres Löschen
│   └── ui/                     # geteilte Widgets, Theme
│
├── models/                     # Modell-Manifeste + Checksums (NICHT die Gewichte)
├── docs/architecture/          # diese Dokumentation
└── scripts/                    # Build/Native-Bindings/Modell-Tools
```

## Verantwortung je Package (v1)
| Package | Verantwortung | Hängt ab von |
|---------|---------------|--------------|
| `common` | Basis-Typen, Result/Error, Logging-Contracts | – |
| `domain` | Fachmodell, Interfaces (`AiEngine`, Repos, `ModelManager`), Policies | `common` |
| `database` | Plain-SQLite/Drift, FTS5, DAOs, Migrationen | `common`, `domain` |
| `audio_engine` | Aufnahme, VAD, Opus, Segmentierung, Crash-Recovery | `common`, `domain` |
| `transcription` | whisper.cpp-Ansteuerung, Satz-Merge | `common`, `domain` |
| `ai_engine` | llama.cpp-Zusammenfassung, `NativeAiEngine` | `common`, `domain` |
| `model_manager` | Modellwahl + sequenzielles Lifecycle | `common`, `domain` |
| `export` | MD/JSON-Export, sicheres Löschen | `common`, `domain` |
| `ui` | Widgets/Theme | `common`, `domain` |

## Regeln
- `domain` und `common` bleiben **framework-frei** (kein Flutter, kein I/O).
- Die App hängt von Packages ab, nie umgekehrt; Engines nur über `domain`-Interfaces.
- **Native Bibliotheken** (whisper.cpp/llama.cpp) sind Build-/Bundling-Artefakte, liegen
  **nicht** im Repo; `models/` enthält nur Manifeste/Checksums, nicht die Gewichte.

## Bewusst NICHT in v1
`backend/sidecar` (v2), `sync/`, `ocr/`, `ai_engine`-RAG/Embeddings (v2). Diese Packages
werden additiv ergänzt, ohne die v1-Struktur umzubauen.


---

# 16 — Roadmap (v1 → v1.1 → v2 → später)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

Wertorientiert und personal-first: zuerst der zuverlässige Kernloop für **dich** auf
**Linux-Desktop**, dann Datenschutz-Härtung, dann Lern-/Wissensfunktionen, zuletzt weitere
Plattformen/Cloud.

## v1 — „Verlässlich aufnehmen, transkribieren, verstehen" (Linux-Desktop)
Der Kernloop, sidecar-frei, CPU-tauglich (FLOOR):
- Aufnahme: Opus, 5-min-Segmente, VAD-Gating, Crash-Recovery
- Transkription: whisper.cpp `large-v3-turbo` (CPU), Zeitstempel + Confidence
- Qualität: unsichere Stellen `[Unklare Passage]`, Wiederholungs-/`no_speech`-Guardrails
- Transkript-Ansicht mit **Sprung zur Audiostelle**, Nutzerkorrektur
- **Volltextsuche** (FTS5)
- **Eine** transkriptbasierte Zusammenfassung (7B GGUF, treu)
- Persistenz: **Plain-SQLite** + Projekt-Ordner
- Export **MD/JSON**, **sicheres Löschen**
- **Sequenzielles Modell-Laden** (Whisper ↔ LLM nie koresident)

**Definition of Done:** Du nutzt EchoNote selbst regelmäßig für echte Vorlesungen und
ziehst es dem bisherigen Vorgehen vor.

## v1.1 — Datenschutz-Härtung (erstes Folge-Ticket)
- **SQLCipher** (AES-256) für die DB + **Schlüsselverwaltung** (libsecret), optional Passcode
- Krypto-Shredding beim Löschen
- *(orthogonal, bewusst nach dem grünen Kernloop)*

## v2 — „Lernen & interagieren" + Desktop-GPU
- Mehrstufige Zusammenfassung (Kurz/Mittel/Ausführlich/Prüfung)
- **RAG-Chat mit Quellen** (sqlite-vec + ONNX-Embeddings, Hybridsuche)
- Karteikarten (SRS) + Quiz
- Knowledge Extraction (Termine/Aufgaben/Definitionen) + Kalender-**Vorschläge**
- Diarization, Kapitelerkennung, erweiterte Quality-Marker
- OCR/Formeln, Export PDF/DOCX/HTML
- **Python-Sidecar + faster-whisper (GPU)** (Mechanik in Spike C validiert), Diarization/OCR
- Modell-Management-UI (Download/Wechsel)

## Später — Plattformen, Sync, Produkt
- **Mobile** (Android/iOS) via whisper.cpp/llama.cpp-FFI
- **Windows** + Packaging (PyInstaller für Sidecar)
- **Sync** (Nextcloud/WebDAV/Syncthing) + E2E
- Team/Cloud-Backend (self-hostable), Web-App, REST/CLI/MCP, Plugins
- Verkauf als Produkt

## Querschnitt (ab v1 mitlaufend)
- Tests (Unit/Integration/Golden), CI/CD (GitHub Actions)
- Anti-Halluzinations-Policies in `domain` (Confidence-Schwelle, VAD, Repetition-Guard)
- Lokales, redigiertes Logging + Crash-Recovery
- Vor v1-Fixierung: Transkriptqualität an 1–2 weiteren echten Vorlesungen gegenprüfen


---

