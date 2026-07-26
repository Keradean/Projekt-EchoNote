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
| 9 | Deutsche Suche/Tokenisierung | **Hybrid: unicode61 (Rang) + trigram (Recall)** | Mittel | Komposita brauchen Substring; ß bleibt ungelöst |

---

## Entscheidung 9 — Tokenisierung der deutschen Volltextsuche (M5)

> Nachgetragen während M5. Diese Entscheidung war in der ursprünglichen B-Runde
> nicht sichtbar, weil sie erst an echten deutschen Transkripten auffällt.

### Problem
Die Volltextsuche soll deutsche Vorlesungstranskripte durchsuchbar machen. Deutsch
stellt zwei Anforderungen, die englischsprachige Defaults nicht erfüllen:
**Umlaute/Diakritika** (wer „Prazision" tippt, meint „Präzision") und vor allem
**Komposita** — Fachsprache besteht aus ihnen: *Zeitquantum, Kontextwechsel,
Betriebssystem, Speicherverwaltung*. Wer „Quantum" sucht, erwartet den Treffer in
„Zeitquantum".

### Anforderungen
- Umlaut-Folding in beide Richtungen (`Prazision` ⇄ `Präzision`, `Uber` → `Über`).
- **Wortbestandteile in Komposita** auffindbar (Recall vor Präzision: eine verpasste
  Erwähnung ist schlimmer als ein zusätzlicher Treffer, den man in einer Zeile verwirft).
- Brauchbares Ranking und Snippets.
- Rein lokal, ohne zusätzliche Abhängigkeit (Offline-First), vertretbare Indexgröße.

### Optionen (an echten deutschen Beispielen **gemessen**, SQLite 3.53)

| Kriterium | A: `unicode61` | B: `trigram` | C: **beide (Hybrid)** |
|-----------|----------------|--------------|------------------------|
| `Prazision` → „Präzision" | ✅ (Default `remove_diacritics 1`) | ✅ (ab `remove_diacritics 1`) | ✅ |
| `Quantum` in „Zeitquantum" | ❌ | ✅ | ✅ |
| `wechsel` in „Kontextwechsel" | ❌ | ✅ | ✅ |
| Fehltreffer `Ohr` → „Rohr", „verbohrt" | ✅ keine | ❌ 2 statt 1 Treffer | ⚠️ nur im Zusatz-Recall |
| Suchbegriff < 3 Zeichen | ✅ | ❌ findet nichts | ✅ (über Teil A) |
| `Masseinheit` → „Maßeinheit" (ß) | ❌ | ❌ | ❌ |
| Ranking (bm25) | ✅ wortbasiert, aussagekräftig | ⚠️ über Trigramme, schwächer | ✅ Worttreffer zuerst |
| Indexgröße (gemessen) | 1× (140 KB) | **2,1×** (300 KB) | ~3× |

### Vor- und Nachteile
- **A+** präzise, kompakt, gutes Ranking. **A−** verfehlt Komposita — genau den Fall,
  der bei deutschem Fachvokabular am häufigsten vorkommt. Für den Lernzweck der
  schwerste Mangel.
- **B+** löst Komposita *und* Umlaute in einem Index. **B−** erzeugt Fehltreffer bei
  kurzen Anfragen (`Ohr` findet `Rohr`), kann unter 3 Zeichen gar nichts finden, und
  das Ranking verliert an Aussagekraft. Wichtig: Die Fehltrefferquote fällt mit der
  Länge des Suchbegriffs stark — bei realistischen Anfragen wie „Scheduling" oder
  „Zeitquantum" ist sie praktisch null; der Schwachpunkt liegt bei genau den kurzen
  Anfragen, die ohnehin wenig taugen.
- **C+** behält präzises, gut sortiertes Wort-Ranking als Primärergebnis und ergänzt
  Komposita-Treffer, die A verschweigen würde. **C−** zwei Indizes, die
  auseinanderlaufen können, ~3× Indexgröße, mehr Schreibaufwand.

### Empfehlung — **C: Hybrid**
Primär `unicode61 remove_diacritics 2` (Wortsuche, Ranking, Snippets), ergänzend
`trigram remove_diacritics 1` für Substring-/Kompositatreffer. Ergebnisse werden
zusammengeführt: **Worttreffer zuerst**, danach zusätzliche Substring-Treffer,
dedupliziert über die Satz-ID.

### Begründung
Der Lernzweck verlangt **Recall** — „wo kam Zeitquantum vor?" darf nicht scheitern,
weil jemand „Quantum" tippt. Reines trigram (B) erkauft das mit unsortierten,
verrauschten Ergebnissen; reines unicode61 (A) verfehlt den häufigsten deutschen Fall.
Der Hybrid trennt beides sauber: Wer ein ganzes Wort trifft, steht oben; Komposita-
Fundstellen kommen darunter, statt zu fehlen. Das Divergenz-Risiko der zwei Indizes
wird eingegrenzt, indem **beide Spiegel ausschließlich in derselben Transaktion**
geschrieben werden (ein Schreibpfad, nicht zwei) — abgesichert durch einen Test, der
Divergenz erzwingen würde.

### Bewusst benannte Grenzen (v1)
1. **ß/ss wird nicht gefaltet.** Weder Tokenizer beherrscht es; „Masseinheit" findet
   „Maßeinheit" nicht. Ein eigener Tokenizer wäre nötig — bewusst **nicht** in v1.
   Sichtbar dokumentiert, statt stillschweigend falsche Erwartung zu erzeugen.
2. **Keine Stammformen.** „laufen" findet „läuft" nicht (kein Stemming/Lemmatisierung).
3. **Substring-Treffer können Fehltreffer sein** (`Ohr` in `Rohr`). Sie stehen bewusst
   **hinter** den Worttreffern.
4. **Keine semantische Suche** — das ist v2 (Embeddings + sqlite-vec, Entscheidung 8).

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
