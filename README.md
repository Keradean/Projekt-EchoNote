# 🎓 EchoNote

> Offline-first KI-Notizsystem für Vorlesungen.

---

EchoNote
EchoNote nimmt Vorlesungen auf, transkribiert sie, macht sie durchsuchbar und erzeugt daraus eine Zusammenfassung, in der jede Aussage auf konkrete Transkriptsätze zurückführbar ist. Die Verarbeitung läuft vollständig lokal auf dem eigenen Rechner — ohne Cloud, ohne Netzverbindung im Betrieb, ohne Telemetrie. Das Projekt ist auf Linux-Desktop zugeschnitten und befindet sich in der Eigenerprobung; v1 ist funktional vollständig, aber nicht als Installationspaket verfügbar.

1. Grundprinzipien
Drei Prinzipien sind nicht verhandelbar. Sie stehen hier nicht als Absichtserklärung, sondern mit der technischen Konsequenz, die sie im Code haben.

Keine Halluzinationen
Die Zusage lautet nicht „das Modell ist angewiesen, nichts zu erfinden" — ein Prompt ist eine Bitte, keine Garantie. Sie wird an vier Stellen erzwungen:

VAD-Gating vor der Transkription. Whisper-Modelle erzeugen bei Stille Phantomtext. Silero-VAD sitzt deshalb unmittelbar vor dem Whisper-Aufruf und entfernt Stille aus dem Modell-Input — nicht aus der Aufnahme (siehe Invariante 2).
Confidence je Satz. Sätze unterhalb der Schwelle werden als [Unklare Passage HH:MM:SS] markiert, in der Oberfläche mit Warnfarbe und kräftiger Kante, nicht dezent ausgegraut. Unsicheres wird gekennzeichnet, nie ergänzt.
Grammatik-erzwungene Belegpflicht. Die Zusammenfassung wird über eine GBNF-Grammatik erzeugt, die eine Aussage ohne Quellenangabe syntaktisch unmöglich macht.
Verwerfen statt Markieren. Ein nachgelagertes Tor (GroundingGate) prüft jede Aussage gegen ihre zitierten Sätze — Referenz-Gültigkeit, harte Sperre auf Zahlen/Datumsangaben, Wortdeckung ≥ 0,6. Unbelegtes wird entfernt, gezählt und bleibt einsehbar. Ab 30 % Verwerfungsquote gilt die ganze Zusammenfassung als abgelehnt und wird gar nicht erst angezeigt: Ein stark gefiltertes Restartefakt sähe vollständig aus, wäre es aber nicht.
Die Grenze dieser Prüfung ist im Produkt benannt, nicht nur in der Dokumentation: „Belegt heißt: Der Wortlaut ist durch die zitierten Sätze gedeckt — der Sinn wurde nicht geprüft." Eine Aussage, die mit denselben Wörtern das Gegenteil behauptet, käme durch. Semantische Prüfung (NLI) ist nicht Teil von v1.

Privacy-First
Kein automatischer Upload, keine Telemetrie, keine Cloud-Dienste. Der einzige vorgesehene Netzvorgang ist ein einmaliger, bestätigter Modell-Download.
Der Speicherort ist wählbar (ECHONOTE_STORAGE_DIR); Daten liegen als Dateien plus eine SQLite-Datenbank darunter.
Löschen löscht wirklich. Fremdschlüssel mit ON DELETE CASCADE räumen die Besitzkette Projekt → Aufnahme → Segment → Satz/Zusammenfassung ab; Datenbank-Trigger verlängern den Cascade bis in die FTS5-Virtualtabellen, die ein Fremdschlüssel nicht erreicht. Ohne diese Trigger blieben gelöschte Inhalte durchsuchbar.
Die Lösch-Bestätigung nennt Zahlen und verspricht nur, was sie einlöst: „im Programm gelöscht" — bereits exportierte Dateien bleiben liegen.
Nicht enthalten in v1: Verschlüsselung at rest. Die Datenbank ist Plain-SQLite; SQLCipher plus Schlüsselverwaltung ist als erstes Ticket nach v1 vorgesehen (siehe §7).

Offline-First
Alle v1-Funktionen laufen ohne Internet. v1 ist sidecar-frei und CPU-only: Die App treibt whisper.cpp und llama.cpp direkt als Subprozess an, es gibt kein Python, keinen Daemon und keinen lokalen Server. Das war ursprünglich anders geplant (Python-Sidecar für GPU-Inferenz) und wurde nach den Phase-1-Spikes zurückgenommen, weil die nativen Runtimes den v1-Funktionsumfang auf dem Zielprofil ohne Python tragen — das vereinfacht die Auslieferung erheblich.

2. Funktionsumfang v1
Stand M0–M8. Jede Zeile beschreibt, was existiert, mit der technisch relevanten Eigenschaft dahinter.

Aufnahme (crash-sicher). Ogg/Opus, 16 kHz mono, ~24 kbps, Segmente à 5 Minuten. Das offene Segment liegt währenddessen als rohes PCM in <audioDir>/.scratch/seg_NNNN.pcm und wird im Sekundentakt fsynct. Rohes PCM hat keinen Container-Zustand: Ein abgeschnittenes Ende bleibt gültiges Audio, während eine abgebrochene Ogg-Datei ihre letzte Page verliert. Beim Start werden liegengebliebene Scratch-Dateien finalisiert — jede unter ihrer eigenen Aufnahme-ID, weshalb jede Aufnahme einen eigenen Ordner hat.

Transkription. whisper.cpp mit large-v3-turbo, deutsch, CPU-only. Eine Warteschlange verarbeitet Segmente mit persistiertem Versuchszähler, Backoff und Dead-Letter-Zustand; nach einem Neustart wird die Arbeit fortgesetzt statt neu begonnen. Jeder Satz trägt Zeitstempel, Confidence und einen audio_ref auf Segment plus segment-relativen Offset.

Transkript lesen und anhören. Klick auf einen Satz öffnet die zugehörige Segmentdatei an der richtigen Position (libmpv über media_kit). Unsichere Passagen sind markiert und gezählt.

Volltextsuche. Zwei FTS5-Indizes: unicode61 remove_diacritics 2 für Wortsuche mit bm25-Ranking und Snippets, trigram für Substring- und Kompositatreffer. Worttreffer stehen immer über Substringtreffern; Treffer springen über denselben Pfad zur Audiostelle wie das Transkript.

Quellenbelegte Zusammenfassung. llama.cpp mit Qwen2.5-7B-Instruct (Q4_K_M), temp 0, GBNF-Grammatik. Map-Reduce über Abschnitte; chunk-lokale Satznummern werden im Code auf globale gehoben, nicht im Prompt. Der Reduce-Schritt läuft durch dasselbe Grounding-Tor wie die Map-Phase — er erzeugt neue Modellausgabe und wäre sonst die Hintertür. Abschnitte, deren Modellausgabe unbrauchbar war, werden als Fehlstelle ausgewiesen statt stillschweigend als „keine Aussagen": Die Grammatik erzwingt mindestens eine Aussage, „null" kann daher keine ehrliche Antwort sein. Jeder Beleg ist anklickbar bis zur Audiostelle.

Export. Markdown und JSON, beide aus derselben Sammelstruktur. Das Dokument trägt die Vorbehalte mit: Beleg je Aussage mit Zeitmarke und Wortlaut, [Unklare Passage]-Marken im Transkript, verworfene Aussagen mit Grund, Fehlstellen und den Disclosure-Hinweis. Ein Anker in die App wäre außerhalb der App wertlos. Das JSON hat einen Leseweg zurück, damit „verlustfrei" prüfbar ist statt behauptet.

Sicheres Löschen. Datenbank samt beider Suchindizes und die Audiodateien der Aufnahmen. Erst Dateien, dann Datenbank: Schlägt eine Dateilöschung fehl, bleibt der Datensatz sichtbar und der Vorgang wiederholbar — andernfalls bliebe eine unsichtbare Audiodatei zurück.

3. Architektur
Aufbau
Dart-pub-Workspace (Monorepo). Abhängigkeiten zeigen immer nach innen:

apps/desktop            Flutter-UI + Riverpod-DI (Composition Root)
  ↓
packages/domain         Entitäten, Verträge, Policies, Grounding-Tor   ← framework-frei
packages/common         Result/AppError, IDs, Logging-Contract         ← framework-frei
  ↑
packages/database       Drift/SQLite + FTS5 + Migrationen
packages/audio_engine   Aufnahme, Segmentierung, Recovery
packages/transcription  whisper.cpp-Anbindung, Queue, VAD
packages/ai_engine      llama.cpp-Anbindung, GBNF, Map-Reduce
packages/model_manager  sequenzielles Laden von Whisper/LLM
packages/export         MD/JSON-Export, sicheres Löschen
domain und common sind framework-frei (kein Flutter, kein I/O) — das ist durch einen Import-Lint-Test in beiden Packages erzwungen, nicht nur vereinbart. Alle Engines liegen hinter Interfaces aus domain; ein späterer GPU-Sidecar kann hinter denselben Verträgen eingesetzt werden, ohne die Anwendungsschicht zu berühren.

Fehlerbehandlung über Result<T> mit AppError{code, userMessage, retryable, details} — keine Exceptions für erwartbare Fehler. details geht ins Log, nie in die Oberfläche.

Invarianten
Sechs Regeln, gegen die nicht gebaut werden darf. Jede existiert, weil ihr Bruch still falsche Ergebnisse erzeugt, nicht weil sie abstürzt.

Sequenzielles Modell-Laden. Whisper und das 7B-LLM liegen nie gleichzeitig im Speicher (siehe §5).
Aufnahme ist lückenlos — kein VAD beim Aufnehmen. Würde Stille schon beim Schreiben verworfen, verschöbe sich die Zeitachse; audio_ref, Sprung zur Quelle und das Source-Grounding wären falsch. VAD sitzt ausschließlich vor dem Whisper-Aufruf.
Crash-sicheres Schreibmodell. Offenes Segment als rohes PCM mit fsync im Sekundentakt, fertige Segmente unveränderlich; Wiederherstellung beim Start über alle Aufnahmeordner.
Zwei Zeitachsen, nie verwechseln. sentence.startMs ist global (Anzeige), audio_ref.offsetMs ist segment-relativ (Wiedergabe). Wer die Gesamtzeit an den Player gibt, springt bei Segment 3 um Minuten daneben — nichts stürzt ab, es stimmt nur nicht. Umrechnung ausschließlich über AudioLocator; es gibt genau einen Sprungpfad für Transkript, Suche und Zusammenfassung.
Ein Schreibpfad für beide Suchindizes. Wort- und Trigram-Index werden nur an einer Stelle und in derselben Transaktion wie der Satz gepflegt. Getrennte Pflege ließe nach einem Absturz einen Index aktuell und den anderen veraltet zurück.
Grounding: verwerfen statt markieren (siehe §1) — und zwar auch persistiert: Ein Datenbank-Trigger entfernt eine gespeicherte Aussage, sobald einer ihrer zitierten Sätze verschwindet. Geprüft wurde gegen genau diese Satzmenge, nicht gegen einen Rest davon.
4. Technologieentscheidungen
Die Vergleiche stammen aus docs/architecture/B-technologieentscheidungen.md; die Phase-1-Spikes haben zwei davon für v1 revidiert (unten markiert).

Flutter statt React Native
Flutter wird verwendet, weil es für diesen Anwendungsfall folgende Vorteile bietet: offiziell unterstützter Linux- und Windows-Desktop; dart:ffi als ausgereifte FFI-Brücke zu C/C++-Bibliotheken (whisper.cpp, llama.cpp, später SQLCipher/sqlite-vec); eine kompilierte Anwendung ohne Web-Runtime; ein Sprach-Stack von der UI bis zur Persistenz. Die Alternative React Native hat folgende Nachteile: kein offizieller Linux-Desktop-Support — für dieses Projekt ein K.-o.-Kriterium —, Windows nur über ein Community-Projekt, umständlichere native Anbindung über JSI/TurboModules und eine größere Angriffsfläche durch die JS-Bridge.

Opus als Aufnahmeformat
Opus wird verwendet, weil es ~7–15 MB pro Stunde Sprache bei sehr geringer Encoding-Last und für Sprache exzellenter Qualität liefert — beides relevant für mehrstündige Aufnahmen. Die Alternativen: WAV ist mit ~110 MB/h zu groß (bleibt als Scratch- und Exportformat), FLAC mit ~55 MB/h ebenfalls, AAC bietet gegenüber Opus keinen Vorteil und bringt Encoder-/Patentfragen mit. Der Nachteil von Opus — der Ogg-Container kann bei Absturz seine letzte Page verlieren — wird nicht durch das Format gelöst, sondern durch das Schreibmodell (Invariante 3).

whisper.cpp mit large-v3-turbo
whisper.cpp wird verwendet, weil es quantisierte Modelle ohne Python direkt als Subprozess/FFI ausführt, auf CPU brauchbar schnell ist und Zeitstempel plus Logprob-Confidence liefert. Die Alternativen: faster-whisper (CTranslate2) ist auf GPU deutlich schneller, setzt aber eine Python-Laufzeit voraus — sie wäre für v1 ein Bundling-Problem ohne Gegenwert auf dem CPU-Zielprofil; Whisper (PyTorch) ist Referenz, aber ineffizient und auf CPU praktisch unbrauchbar; Parakeet/NeMo ist englischzentriert und NVIDIA-gebunden; Cloud-APIs (Deepgram, Azure, Google) verletzen Privacy-First und kommen allenfalls als ausdrückliches Opt-in in Frage.

Revidiert durch Spike B: Ursprünglich war faster-whisper als Desktop-Pfad vorgesehen. Gemessen (CPU-only, 8 Threads) transkribiert large-v3-turbo mit 2,9× Echtzeit bei 2,0 GB Peak-RAM, während small Fachbegriffe verstümmelt und in Wiederholungsschleifen läuft. Damit trägt whisper.cpp v1 allein — und v1 kommt ohne Python aus. small bleibt nur als Ultra-Low-Resource-Fallback mit Warnung.

llama.cpp / GGUF mit Qwen2.5-7B
llama.cpp wird verwendet, weil es dieselbe Modellfamilie (GGUF) von der Server-GPU bis zum ARM-Gerät trägt, quantisierte Modelle im RAM-Budget ausführt und ohne Daemon einbettbar ist. Die Alternativen: Ollama ist ein Wrapper um llama.cpp mit besserer Bedienbarkeit, aber Daemon-basiert und nicht einbettbar — es bleibt optional, nie Voraussetzung; ONNX Runtime ist für autoregressive LLMs unhandlich (sinnvoll für Hilfsmodelle wie Embeddings, VAD, OCR); Transformers/PyTorch ist zu schwer für die Auslieferung.

Untergrenze aus Spike A: Qwen2.5-3B erfand in der Prüfung einen bestätigten Klausurtermin und ist damit für „keine Halluzinationen" unbrauchbar. 7B bestand; gemessen ~37 s je Vorlesungszusammenfassung bei 7,9 GB Peak-RAM. Die 7B-Klasse ist deshalb harte Untergrenze, nicht Komfortwahl.

GBNF statt JSON-Schema
Die Ausgabestruktur wird über eine GBNF-Grammatik erzwungen, nicht über die JSON-Schema-Option von llama.cpp. Grund: -j/-jf ist in der eingesetzten llama.cpp-Revision defekt — jedes Schema scheitert mit „Failed to initialize samplers". GBNF funktioniert und leistet dasselbe: Eine Aussage ohne Quellenangabe ist syntaktisch nicht erzeugbar. Die Grammatik deckelt zusätzlich die Anzahl der Aussagen je Lauf; ohne diesen Deckel erzeugte das Modell bei großzügigem Token-Budget eine Wiederholungsschleife (74 Aussagen aus 44 Sätzen), an der anschließend der Verdichtungsschritt erstickte.

Drift/SQLite mit FTS5
Drift wird verwendet, weil es einen relationalen SQLite-Unterbau mit generierter Typsicherheit, versionierten Migrationen, FTS5-Volltextsuche und einem Pfad zu SQLCipher/sqlite-vec in derselben Datei bietet. Die Alternativen: Isar hat einen unsicheren Pflegestatus, was bei Priorität „Wartbarkeit" ein Risiko ist; Hive ist ein Key-Value-Store und für dieses relationale Modell ungeeignet; rohes sqflite funktioniert, kostet aber Typsicherheit und Migrationskomfort — genau das, was Drift kapselt.

Wichtige Einschränkung aus der Praxis: Drifts references() erzeugt keine DDL-Fremdschlüssel (es dient der typsicheren Join-API). Echte Constraints inklusive CASCADE brauchen customConstraint, und SQLite prüft Fremdschlüssel nur mit PRAGMA foreign_keys = ON pro Verbindung.

Hybride Tokenisierung der Suche (unicode61 + trigram)
Beide Indizes werden verwendet, weil deutsche Fachsprache aus Komposita besteht: Wer „Quantum" sucht, erwartet den Treffer in „Zeitquantum". Die Alternativen, an echten deutschen Transkripten gemessen: nur unicode61 liefert präzises Ranking und einen kompakten Index, verfehlt aber genau diesen Kompositafall; nur trigram löst Komposita und Umlaute, erzeugt jedoch Fehltreffer bei kurzen Anfragen (Ohr findet Rohr), findet unter drei Zeichen gar nichts und hat ein schwächeres Ranking. Der Hybrid kostet ~3× Indexgröße und zwei Schreibpfade — Letzteres wird durch Invariante 5 entschärft.

Bewusst benannte Grenzen: ß/ss wird nicht gefaltet („Masseinheit" findet „Maßeinheit" nicht), es gibt kein Stemming, und semantische Suche ist nicht Teil von v1.

Sequenzielles statt koresidentes Modell-Laden
Gemessen (VmHWM, CPU-only): Whisper large-v3-turbo 1804 MB, Qwen2.5-7B-Q4 7547 MB. Sequenziell ergibt das 7,5 GB + ~3 GB für OS und Anwendung = 10,6 GB von 16 GB; koresident wären es 12,4 GB — zu nah an der Grenze, um auf dem Zielprofil verlässlich zu sein. Der Ablauf ist deshalb: Whisper laden → transkribieren → entladen → LLM laden → zusammenfassen. Durchgesetzt wird das von einem ModelManager, unter dessen Sperre beide Läufe stehen; der Nachweis gehört gemessen, nicht behauptet.

5. Zielhardware
Zwei Profile, und nur eines davon ist maßgeblich:

CEILING (Entwicklungsmaschine): RTX 4080 16 GB VRAM, 16C/32T, 31 GiB RAM. Das ist die Obergrenze, kein Zielwert — Messungen darauf sind irreführend, wenn nicht explizit CPU-only und mit ~8 Threads gefahren wird.
FLOOR (maßgeblich): 16 GB RAM, CPU-only, keine dedizierte GPU. iGPU/Vulkan ist Bonus, nie Voraussetzung.
Das Pass-Kriterium lautet: korrektes, treues Ergebnis offline auf dem FLOOR. Langsam oder asynchron ist ausdrücklich erlaubt — Echtzeit ist nicht gefordert, weil der Ablauf (erst aufnehmen, danach transkribieren) ohnehin asynchron ist.

Was der FLOOR erzwingt: sequenzielles Modell-Laden statt Koresidenz; 7B als LLM-Obergrenze und Untergrenze; large-v3-turbo statt eines größeren Modells; keine GPU-Abhängigkeit im Code; kein Python-Bundle.

6. Bewusst nicht in v1
Kein Mangel, sondern der MVP-Schnitt: v1 soll zeigen, dass die Kette Aufnahme → Transkript → Suche → belegte Zusammenfassung trägt. Alles, was diesen Beweis nicht führt, ist verschoben.

Nicht enthalten	Begründung der Abgrenzung
Verschlüsselung at rest (SQLCipher + libsecret)	Orthogonal zum Kernloop; beweist nichts über Aufnahme→Transkript→Zusammenfassung. Erstes Ticket nach v1. Bis dahin schützt die Dateisystemverschlüsselung des Systems.
RAG-Chat mit Quellen	Hoher Wert, aber erst sinnvoll, wenn Transkript, Index und LLM stabil stehen.
Karteikarten (SRS), Quiz	Bauen auf Wissensobjekten auf, die v1 nicht erzeugt.
Knowledge Extraction (Termine, Aufgaben, Definitionen), Kalender-Integration	Eigene, fehleranfällige Pipeline; setzt ein solides Transkript voraus.
Diarization (Sprechertrennung), Kapitelerkennung	Gehören in den GPU-/Sidecar-Pfad; für den Kernloop nicht nötig.
OCR, Tafelbild, PDF, Formeln → LaTeX	Zweiter Eingabekanal mit großem Aufwand.
Mehrstufige Zusammenfassungen	Eine Stufe muss zuerst zeigen, dass Treue überhaupt trägt.
Mobile, Windows, Installationspaket	v1 ist auf Linux-Desktop zugeschnitten; Paketierung ist ein eigenes Thema.
Synchronisation / Cloud	Widerspricht der lokalen Ausrichtung, solange kein E2E-Konzept steht.
PDF-/DOCX-/HTML-Export	MD und JSON decken Portabilität und Weiterverarbeitung ab.
Noise Reduction, Loudness-Normalisierung	Nur VAD-Gating; Verbesserung, nicht kernentscheidend.
7. Installation und Start
Ehrlicher Ist-Zustand: Es gibt kein Installationspaket. Die Anwendung wird aus dem Repository gebaut und gestartet. Die Modelle und die nativen Runtimes liegen bewusst außerhalb des Repositories (~9,5 GB).

Voraussetzungen
Komponente	Anforderung
Flutter	3.44.8 (stable) oder neuer, Dart-SDK ≥ 3.12
Linux-Desktop-Toolchain	clang, cmake, ninja-build, pkg-config, GTK-3-Entwicklungspakete (flutter doctor prüft das)
ffmpeg	im PATH — für Mikrofonaufnahme (PulseAudio/PipeWire), Opus-Encoding und Dekodierung nach WAV
libmpv	für die Wiedergabe (media_kit)
whisper.cpp	CPU-only-Build, build/bin/whisper-cli
llama.cpp	CPU-only-Build, build/bin/llama-cli
Modelle	ggml-large-v3-turbo.bin (~1,5 GB), ggml-silero-v5.1.2.bin (~0,9 MB), Qwen2.5-7B-Instruct-Q4_K_M.gguf (~4,5 GB)
Erwartet werden Runtimes und Modelle unter ~/echonote-spike-cache/ (llama.cpp/, whisper.cpp/, models/); der Pfad ist über ECHONOTE_MODEL_DIR überschreibbar. Ohne das VAD-Modell greifen nur die Whisper-internen Schwellen — dann können Stille-Passagen wieder Phantomtext erzeugen.

Die Runtimes werden bewusst ohne -DGGML_NATIVE=ON gebaut, damit die Messungen nicht versehentlich von AVX-512 der Entwicklungsmaschine profitieren:

cmake -B build -DGGML_CUDA=OFF -DGGML_NATIVE=OFF -DLLAMA_CURL=OFF \
      -DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release -j 8 --target llama-cli   # bzw. whisper-cli
Starten
flutter pub get
cd apps/desktop && flutter run -d linux
Der Speicherort ist über ECHONOTE_STORAGE_DIR wählbar (Standard: ~/EchoNote); dort liegen echonote.sqlite, audio/<aufnahme-id>/ und export/.

cd apps/desktop && flutter build linux --release
ECHONOTE_STORAGE_DIR=$HOME/EchoNote ./build/linux/x64/release/bundle/echonote
Tests
dart analyze                                   # muss "No issues found!" melden
cd packages/<paket> && dart test               # reine Dart-Pakete
cd apps/desktop && flutter test                # Widget- und Anwendungstests
Integrationstests laufen gegen die echte Linux-Anwendung und brauchen ein Gerät (-d linux); sie decken den Sprung zur Audiostelle, die Suche, den Weg von einer Summary-Aussage zum Ton, Export/Löschen und die Aufnahme am echten Mikrofon ab. Der Zusammenfassungs-Test lädt dabei echte Modelle und läuft einige Minuten.

8. Projektstatus
v1 ist funktional vollständig (M0–M8) und befindet sich in der Eigenerprobung. 182 automatisierte Tests sowie fünf Integrationstestdateien gegen die echte Anwendung laufen grün.

Gemessene Abnahmewerte aus den Modulen (Details in docs/architecture/v1-backlog.md):

Aufnahme: Kill-Test und 2-Stunden-Dauerlauf bestanden (synthetische Quelle, echter ffmpeg-Encoder); Mikrofonlauf bisher nur über Sekunden.
Transkription: gemessene Modellsequenz, nachgewiesene VAD-Wirkung, Wiederaufnahme der Warteschlange nach Neustart.
Zusammenfassung am echten Vorlesungstranskript: Verwerfungsquote 25,8 % in der Map-Phase, 12,5 % in der Verdichtung; alle Belege innerhalb ihres eigenen Abschnitts; Modell nach dem Lauf entladen.
Der Weg von einer Aussage zur Audiostelle wurde akustisch gegengeprüft: Die angesprungene Stelle wurde erneut transkribiert und mit dem Quellsatz verglichen (100 % Wortdeckung).
Offene Abnahmen — keine Programmierung, sondern Nutzung:

Ein echter Mikrofonlauf über 20–30 Minuten. Der Dauerlauf war synthetisch; die Taktung echter Aufnahmehardware verhält sich anders, und der aussagekräftige Punkt liegt am Ende einer langen Aufnahme (Zeitachse gegen Wanduhr).
Regelmäßige Eigennutzung an echten Vorlesungen. Ob die verdichteten Aussagen zum Lernen ausreichen, entscheidet die Nutzung — nicht ein Test. Sollte die Ausbeute zu dünn sein, wird die Verdichtung gelockert, nicht das Grounding-Tor.
Ein Diagnose-Panel ist vorgesehen, sobald es beim Nutzen vermisst wird — nicht vorher.

9. Dokumentation
Datei	Inhalt
docs/architecture/00-MVP-SCOPE.md	v1-Schnitt, Nicht-Ziele, Erfolgskriterien
docs/architecture/B-technologieentscheidungen.md	Alle Technologieentscheidungen im Schema Problem → Anforderungen → Optionen → Empfehlung → Begründung
docs/architecture/v1-backlog.md	Module M0–M8 mit den gemessenen Abnahmeergebnissen
docs/architecture/M6-grounding-konzept.md	Aufbau und Grenzen des Grounding-Tors
spikes/PHASE-1-SUMMARY.md	Risiko-Spikes und die daraus revidierten Annahmen
CLAUDE.md	Arbeitsanweisungen, Invarianten, bekannte Umgebungsfallen
Dokumentation und Commit-Nachrichten sind auf Deutsch.
