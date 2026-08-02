# v1 — Ticket-Backlog (Module M0…M7)

> **Kein Code.** Umsetzungsplan für v1, abgeleitet aus den v1-Architektur-Kapiteln und den
> Phase-1-Spikes. Ersetzt den groben M0…M7-Entwurf aus `../mvp-plan.md`. Reihenfolge =
> empfohlene Baureihenfolge. Produktionscode erst nach Freigabe dieses Backlogs (Phase 3).

## Ausgangslage (bereits de-risked durch Spikes)
- **Transkriptions-Qualität/Tempo** (whisper `large-v3-turbo`, CPU) → Spike B ✅
- **Treue Zusammenfassung ohne Halluzination** (llama.cpp 7B) → Spike A ✅
- **Sidecar-Mechanik** validiert, aber für v1 **nicht** benötigt → Spike C ✅
- **Sequenzielles Modell-Laden** als RAM-Notwendigkeit belegt → Spike A/B ✅
- **Noch NICHT gespiket:** die **crash-sichere Langzeit-Aufnahme** (der ursprüngliche
  „SPIKE-2" wurde durch A/B/C ersetzt) → höchstes verbleibendes Integrationsrisiko, siehe M2.

## Legende
Jedes Modul nennt **Ziel**, **Abhängigkeiten** (Kapitel + Vormodule) und ein **testbares
Fertig-Kriterium (DoD)**.

---

## M0 — Projekt-Skelett & Domain-Verträge
- **Ziel:** Monorepo + Packages anlegen (Kap. 15), Domain-Interfaces definieren
  (`AiEngine`, `RecordingController`, `ModelManager`, Repositories, `Exporter`), `Result/
  AppError` (Kap. 06), Riverpod-DI mit Stub-Implementierungen, CI (GitHub Actions).
- **Abhängigkeiten:** Kap. 02, 06, 15 — keine Vormodule.
- **DoD (testbar):**
  - `flutter analyze` + `flutter test` laufen grün in CI.
  - Alle Domain-Interfaces kompilieren; ein Smoke-Test verdrahtet Stub-Impls über DI und
    ruft je Interface eine Methode auf (liefert Stub-Ergebnis).
  - `domain`/`common` haben **keine** Flutter-/I/O-Abhängigkeit (Import-Lint prüft das).

## M1 — Persistenz-Fundament (Plain SQLite)
- **Ziel:** Drift-Schema für v1-Entitäten (Project/Recording/Segment/TranscriptSentence/
  Summary), FTS5-Tabelle, Migrationen, Repository-Impls (Kap. 05).
- **Abhängigkeiten:** Kap. 05 · M0.
- **DoD (testbar):**
  - Integrationstest: Projekt anlegen → Recording/Segmente/Sätze schreiben und lesen
    (Round-Trip identisch).
  - Migrationstest v0→v1 läuft; DB-Backup-vor-Migration greift.
  - FTS5-Query auf eingeseedete Sätze liefert erwartete Treffer inkl. `audio_ref`.

## M2 — Audio-Engine / Aufnahme ✅ **ABGESCHLOSSEN**
> **Abnahme-Ergebnisse:**
> - **Kill-Test (SIGKILL mitten in der Aufnahme):** fertige Segmente intakt, genau ein
>   Scratch übrig, Recovery stellt es her; Verlust im Sekundenbereich. ✅
> - **2-h-Dauerlauf (120 min, 5-min-Segmente, echter libopus-Encoder):** 24 Segmente,
>   **7117 s gemeldet == 7117 s auf Platte** (per `ffprobe` an den echten Opus-Dateien
>   gegengeprüft), **0 Scratch-Reste**, **Peak-RSS konstant 190 MB** über die volle
>   Laufzeit — kein Leck, keine Drift. ✅
> - Echter Mikrofonpfad (ffmpeg→libopus): 4 gültige Segmente, 11899 ms erfasst bei
>   12135 ms Laufzeit. ✅
>
> **Einordnung der 83 s Differenz im Dauerlauf** (7200 s Laufzeit vs. 7117 s Audio):
> Das ist **kein Schreibverlust** — Meldung und Plattenbestand stimmen exakt überein und
> es blieb kein Scratch zurück. Die Differenz ist der Nachlauf der **synthetischen**
> Testquelle (Yield + `sleep` akkumuliert ~1,2 % Drift pro Zyklus). Ein Mikrofon läuft
> auf der Hardware-Clock und driftet so nicht.
>
> **Offenes Restrisiko (vor v1-Abschluss, nicht jetzt):** Der Dauerlauf nutzt die
> Fake-PCM-Quelle — er belegt Schreiblast/fsync/Rollover/RAM, **nicht** die reale
> Mikrofon-Backpressure über Stunden (echter Mic-Pfad bisher nur ~12 s). **Einmal einen
> mittleren echten Mic-Lauf (~20–30 min) fahren.**

- **Ziel:** Mikrofon → PCM → **VAD-Gating** → Opus → 5-min-Segmente, `fsync`/Finalisierung,
  PCM-Ringpuffer, **Crash-Recovery** (Kap. 03, 04, 13). Segment-Rows via M1 persistieren.
- **Abhängigkeiten:** Kap. 03/04/13 · M0, M1.
- **DoD (testbar):**
  - ≥2 h Dauerlauf ohne Verlust; alle Segmente sauber finalisiert (`sha256`, `finalized`).
  - **Kill-Test:** Prozess während der Aufnahme hart beenden → Recovery beim Neustart stellt
    bis auf **wenige Sekunden** wieder her; Aufnahme wiederaufnehmbar.
  - Pause/Resume erzeugt konsistente Segmentgrenzen; Peak-RAM/CPU im FLOOR-Budget.

## M3 — Model-Manager + Transkription ✅ **ABGESCHLOSSEN**
> **Abnahme-Ergebnisse:**
> - **VAD-Wirkung belegt:** 30 s reine Stille → **ohne** VAD erfindet Whisper
>   `" Untertitelung des ZDF, 2020"`, **mit** Silero-VAD **0 Segmente**. ✅
> - **Queue-Wiederaufnahme:** echter SIGKILL mitten in der Transkription → Job überlebt
>   als `inProgress`, wird beim Neustart zurückgeholt (**nicht verloren**) und genau
>   **einmal** neu verarbeitet (`engine.calls == 1`); Teilergebnis wird atomar **ersetzt**,
>   nicht ergänzt. Retry/Backoff→`dead_letter` mit persistiertem Zähler (Schema v2). ✅
> - **ModelManager gemessen:** Whisper **1804 MB**, 7B-LLM **7547 MB**; nach Whisper kein
>   resident Prozess mehr, LLM startet erst danach. Sequenziell 7547 MB + ~3 GB OS/App =
>   **10,6 GB** von 16 GB FLOOR (koresident wären 12,4 GB). ✅
> - **Zusammengesetzter Real-Pfad:** echtes Audio → M2-SegmentWriter (Opus) → DB → Queue →
>   ModelManager → echtes whisper.cpp → persistierte Sätze → FTS-Treffer. ✅
>
> **An der Naht gefunden und behoben:** whisper.cpp liest in diesem Build **kein Opus**
> (miniaudio, kein ffmpeg einkompiliert) — M2 schreibt aber Opus. Alle Unit-Tests waren
> grün, die Pipeline wäre trotzdem gebrochen. `WhisperCliRunner` dekodiert Segmente jetzt
> vor dem Aufruf nach 16 kHz mono WAV.

- **Ziel:** `ModelManager` mit **sequenziellem Laden/Entladen** (Kap. 09); Transcription-
  Engine (whisper.cpp `large-v3-turbo`, CPU) → Sätze mit Zeitstempel/Confidence; Merge;
  **ASR-Guardrails** (VAD, `no_speech`, Wiederholungs-Erkennung, Kap. 11/12). Persistente Queue.
- **Abhängigkeiten:** Kap. 09/11/12 · M1, M2. Nutzt Spike-B-Erkenntnisse.
- **DoD (testbar):**
  - Aufgenommene Segmente werden zu einem Gesamttranskript mit korrekten `audio_ref`s.
  - Wiederholungsschleifen-Testfall (künstlich) wird abgeschnitten + markiert, nicht gespeichert.
  - **VAD-Wirkung belegt (nicht nur Verdrahtung):** eine reine Stille-Passage erzeugt
    **ohne** VAD Phantomtext, **mit** VAD kein Transkript. Nachweis am echten Modell.
  - **Queue-Wiederaufnahme nach Neustart (der harte Teil):** ein Job, der beim Prozesstod
    mitten in `in_progress` stand, ist nach dem Neustart **weder verloren noch läuft er
    doppelt** (Reclaim verwaister Jobs). Zusätzlich: Fehler isolieren je Segment
    (Retry/Backoff → `dead_letter`).
  - **`ModelManager`-Durchsetzung GEMESSEN, nicht behauptet:** echtes Whisper laden →
    transkribieren → entladen mit **belegtem Peak-RSS-Abfall (VmHWM, wie in den Spikes)** →
    erst danach ist ein LLM-Load erlaubt. Das ist die FLOOR-OOM-Absicherung, kein Smoke-Test.

## M4 — Transkript-Ansicht, Audio-Sprung & Markierung ✅ **ABGESCHLOSSEN**
> **Abnahme-Ergebnisse:**
> - **Satz-Granularität justiert:** `maxSegmentChars` **60** (+ `-sow`) als v1-Default, an
>   echtem Vorlesungsaudio gemessen: Sätze von median **5,2 s → 2,8 s**. Trennt an
>   Wortgrenzen sogar natürlicher als 90 (dort entstehen Waisen-Fragmente wie
>   „Philosoph?"). Wirkt doppelt: Klick-Sprung **und** M6-Beleg-Einheit.
> - **Zeitstempel-Präzision:** Satzgrenzen kommen jetzt vom **ersten/letzten echten Token**
>   statt vom Segment-Rahmen. An echtem Audio lag der Rahmen bis **230 ms** vor dem ersten
>   gesprochenen Wort — genau die Größenordnung, die beim Klicken auffällt. Auf den
>   Segment-Rahmen begrenzt, damit ein Ausreißer nie aus dem Segment führt.
> - **Unsicherheit ist unübersehbar:** Warnbanner über der Liste, Warnfläche + 6 px rote
>   Kante, Icon, `[Unklare Passage HH:MM:SS]` in Fehlerfarbe/fett, Confidence in Prozent.
>   Bewusst **nicht** ausgegraut. Per Golden-Bild visuell abgenommen.
> - **Segmentgrenzen-Mapping:** `AudioLocator` (rein, framework-frei) mit 15 Tests inkl.
>   Grenzfällen (exakt auf der Grenze → Folge-Segment, Hin-/Rückrechnung verlustfrei,
>   Konsistenzprüfung beider Zeitachsen).
> - **Echte App, echtes Audio, echtes libmpv:** Integrationstest fährt die reale Widget-
>   Ansicht gegen echte Opus-Segmente und `media_kit`; Klick auf einen Satz in **Segment 2**
>   landet bei 30 000 ms statt 50 000 ms. **Mutationsprobe bestanden**: mit absichtlich
>   falschem Offset schlägt der Test fehl (erwartet 30 000, gemessen 50 000) — der Test hat
>   also Zähne. Der Segment-1-Fall bleibt dabei grün, was zeigt, warum der **cross-segment**
>   Fall der entscheidende ist.
> - App startet und läuft stabil (`flutter run`/Bundle, 45 s, keine Dart-Exception).
>
> **Zwei echte Bugs gefunden — beide erst im Real-Pfad, nicht im Unit-Test:**
> 1. **Sprungziel wurde von libmpv überschrieben.** Nach `open()` meldet libmpv Position 0;
>    diese Meldung überschrieb das Sprungziel. Ein Beobachter sah „Segment 2, Position 0"
>    und rechnete 20 000 statt 30 000. Behoben über ein Sprungziel, das führt, bis die
>    gemeldete Position innerhalb der Toleranz ankommt.
> 2. **Layout-Overflow in der Zeitstempel-Spalte** (Golden-Bild zeigte Flutters
>    Overflow-Marker). Latent mit Roboto, real bei größerer Systemschrift. Text ist jetzt
>    `Flexible` mit `clip`.
>
> **Offen (bewusst, nicht v1-blockierend):** Nutzerkorrektur (`edited_by_user`) ist im
> Datenmodell und in der Anzeige vorhanden, aber noch **ohne Bearbeiten-UI** — das Feld
> wird bisher nur gerendert, nicht gesetzt. Nachziehen, sobald die Transkript-Seite eine
> Bearbeiten-Interaktion bekommt.
>
> **Prüf-Einschränkung:** Unter Wayland ohne `grim`/`xdotool` ist kein maus-gesteuerter
> Klick auf das native Fenster automatisierbar. Ersatz: Integrationstest gegen die echte
> Widget-Ansicht + echten Player, Golden-Bild für die visuelle Beurteilung, echter
> App-Start zur Laufzeitprüfung.
- **Ziel:** UI: Sätze anzeigen, **Klick → Audio an `audio_ref`**; unsichere Stellen als
  `[Unklare Passage]` hervorheben; Nutzerkorrektur (`edited_by_user`) (Kap. 12).
- **Abhängigkeiten:** Kap. 12 · M3.
- **DoD (testbar):**
  - Widget-/Golden-Test: unsichere vs. sichere Sätze korrekt dargestellt. ✅
  - Klick auf einen Satz positioniert die Audiowiedergabe an der erwarteten Stelle (±Toleranz). ✅
  - Nutzerkorrektur persistiert und überschreibt Confidence-Markierung. ⏳ (Feld + Anzeige
    vorhanden, Bearbeiten-UI offen — siehe oben)

## M5 — Volltextsuche ✅ **ABGESCHLOSSEN**
> **Abnahme-Ergebnisse:**
> - **Deutsche Tokenisierung als dokumentierte Entscheidung** (B, Entscheidung 9):
>   Hybrid aus `unicode61 remove_diacritics 2` (Wortsuche, Rang, Snippet) und
>   `trigram remove_diacritics 1` (Substring/Komposita). An echten Beispielen gemessen,
>   Optionen A/B/C im 6-Schritte-Schema gegenübergestellt.
> - **Komposita gelöst:** `Quantum` findet „Zeitquantum", `wechsel` findet
>   „Kontextwechsel", `verwaltung` findet „Speicherverwaltung". ✅
> - **Umlaut-Faltung:** `Prazision` ⇄ „Präzision", `Uber` → „Über", `Ausfuhrung` →
>   „Ausführung", unabhängig von Groß-/Kleinschreibung. ✅
> - **Rangfolge:** exakter Worttreffer („Prozess") steht über dem Kompositum-Treffer
>   („Prozessverwaltung") — sonst verdrängt das Kompositum den echten Treffer. ✅
> - **Schema v3 + Migration:** Tokenizer-Wechsel erzwingt Neuaufbau **und** Neubefüllung
>   der Indizes. Migrationstest prüft, dass die Kompositum-Suche vorher leer ist und
>   danach trifft — ein bloßes „Tabelle existiert" würde den stillen Fehler durchlassen.
>   **Real verifiziert:** die bestehende M4-Datenbank wurde beim App-Start migriert
>   (`user_version 3`, alle Sätze in beiden Indizes, alle drei Suchmodi treffen). ✅
> - **Index-Konsistenz (Crash-Safety auf Suchebene):** Beide Spiegel laufen über **einen**
>   Schreibpfad in **derselben** Transaktion. Test mit erzwungenem Schreibfehler mitten im
>   Vorgang belegt, dass Satz und beide Indizes gemeinsam zurückgerollt werden — sonst
>   fände die Suche Geistertreffer ohne zugehörigen Satz. ✅
> - **Sprung über den M4-Pfad:** Die Suche nutzt `AudioLocator` + `SegmentAudioPlayer`
>   unverändert; kein zweiter Zeitachsen-Pfad. Integrationstest in der echten App:
>   Treffer in **Segment 2** landet bei 30 000 ms (nicht 10 000, nicht 50 000). ✅
> - **Eingabe-Robustheit:** Nutzereingabe wird als FTS5-Phrase gequotet — `Ein-/Ausgabe`,
>   `AND`, `foo*`, `"` sind Suchtext, nicht Syntax (sonst Absturz statt Suche). ✅
>
> **Benannte v1-Grenzen** (dokumentiert in B-9, nicht stillschweigend):
> 1. **ß/ss wird nicht gefaltet** — „Masseinheit" findet „Maßeinheit" nicht. Kein
>    Tokenizer beherrscht es; ein eigener wäre nötig. Bewusst nicht in v1.
> 2. **Kein Stemming/Lemmatisierung** — „laufen" findet „läuft" nicht.
> 3. **Substringtreffer können Fehltreffer sein** (`Ohr` in `Rohr`); sie stehen deshalb
>    hinter den Worttreffern.
> 4. Semantische Suche ist v2 (Embeddings + sqlite-vec).
>
> **Nebenbefund → in M5.5 behoben** (siehe unten): Die Tabellen trugen keine
> Fremdschlüssel; `references()` erzeugt in Drift keine `REFERENCES`-Klausel.

## M5.5 — Referenz-Integrität ✅ **ABGESCHLOSSEN**
> **Warum vorgezogen:** Der Befund war kein Schönheitsfehler, sondern ein **aktiver
> Defekt mit Privacy-Wirkung**. Gemessen vor der Behebung: Ein gelöschtes Projekt ließ
> Aufnahmen, Segmente, Sätze **und beide Suchindizes** zurück — der Inhalt blieb
> vollständig durchsuchbar. Da M6 sein Source-Grounding (Aussage→Satz→Zeitstempel) auf
> genau diese Referenzen stützt, wurde M5.5 **vor** M6 gezogen.
>
> **Umfang — zwei Teile, die beide nötig sind:**
> - **Fremdschlüssel mit `ON DELETE CASCADE`** über die Besitzkette
>   Projekt→Aufnahme→Segment→Satz/Summary. Erkenntnis: `references()` allein erzeugt in
>   Drift **keine** DDL-Constraint (es dient der typsicheren Join-API) — nötig ist
>   `customConstraint`. Schema v4 baut die Tabellen dafür neu auf (SQLite kennt kein
>   `ALTER TABLE … ADD CONSTRAINT`).
> - **DB-Trigger für die Suchindizes.** `CASCADE` erreicht `sentences_fts`/
>   `sentences_trigram` **nicht** — FTS5-Virtualtabellen können kein Constraint-Ziel
>   sein. Ohne Trigger wären die Tabellen aufgeräumt, die Inhalte aber weiter auffindbar.
>   Der Trigger sitzt bewusst in der DB, nicht im Repository: Er gilt für jeden
>   Löschpfad, auch für Cascades, die kein Dart-Code anfasst.
>
> **Migration bereinigt den Altbestand aktiv** — der Rebuild verhindert nur *künftige*
> Waisen; bereits vorhandene würden sonst sauber ins neue Schema mitwandern.
>
> **Im Real-Test gefundener Logikfehler (nur dort sichtbar):** Die Bereinigung lief
> zunächst *kindzuerst*. Falsch — Verwaisung pflanzt sich von der Wurzel **abwärts**
> fort: Beim Prüfen der Sätze existierte die Aufnahme noch, sie galten als gültig; erst
> deren späteres Entfernen machte sie zu Waisen. Der Unit-Test verdeckte das, weil dort
> die v4-Tabellen bereits CASCADE hatten und automatisch nachräumten. Behoben durch
> **Reihenfolge von der Wurzel abwärts**; der Test ruft jetzt die **echte**
> `purgeOrphans`-Implementierung unter Migrationsbedingungen (Fremdschlüssel aus) auf
> statt einer Kopie der SQL-Folge.
>
> **Abnahme (gemessen, real):**
> - Fremdschlüssel greifen: Satz/Segment mit unbekannter Aufnahme wird abgelehnt. ✅
> - Projekt löschen leert alle Kindtabellen **und** beide Indizes; alle drei Suchmodi
>   liefern 0 Treffer. ✅
> - Anderes Projekt bleibt dabei unberührt und durchsuchbar. ✅
> - **Echte v3→v4-Migration** mit vorab eingepflanzter Waise: vorher in allen drei Modi
>   findbar, danach überall verschwunden; gültiger Bestand intakt (4/4/4);
>   **FK-Verstöße 2 → 0**. ✅
> - **End-to-End an der echten migrierten DB:** Projekt löschen → 0/0/0/0 in allen
>   Kindtabellen, 0/0 in beiden Indizes, 0 Treffer in allen Suchmodi, 0 FK-Verstöße. ✅
> - **Mutationsprobe:** Trigger entfernt → Indexzeilen überleben den Cascade, Test
>   schlägt genau an der Trigger-Zusage fehl. ✅
>
> **Nebeneffekt:** Die Löschsemantik für M7 („Projekt sicher löschen") ist damit vorab
> geklärt statt dort improvisiert.
- **Ziel:** FTS5-Suche über Transkripte in der UI; Treffer → Sprung zur Audiostelle (Kap. 05).
- **Abhängigkeiten:** Kap. 05 · M1, M3, M4.
- **DoD (testbar):**
  - Suche nach bekanntem Begriff liefert die richtigen Sätze, nach Ranking sortiert. ✅
  - Treffer-Klick springt zur Audiostelle (nutzt M4). ✅
  - Umlaut-/Teilwortsuche verhält sich definiert (dokumentierter Tokenizer). ✅

## M6 — Zusammenfassung (7B, eine Stufe)
- **Ziel:** Summary-Engine (llama.cpp 7B, `temp 0`, strenger Prompt) → `summary.md`,
  **treu, Unsicherheit erhalten**; läuft nach Transkription (sequenzielles Laden mit M3)
  (Kap. 11). Anti-Halluzination wird **erzwungen**, nicht nur getestet.
- **Abhängigkeiten:** Kap. 11 · M3. Nutzt Spike-A-Prompt/Setup.
- **DoD (testbar) — Erzwingung zuerst, Regressionstest zusätzlich:**
  - **(a) Source-Grounding erzwungen:** jede Aussage der Zusammenfassung trägt einen
    Transkript-Beleg (Zeitstempel/Satz-Referenz). Belegfreie Aussagen werden nicht
    ausgegeben — ein Grounding-Check nach der Generierung verwirft/markiert sie.
    *Testbar:* jede Summary-Aussage ist auf ≥1 Transkriptsatz rückführbar; der Test
    schlägt fehl, sobald eine belegfreie Aussage erscheint.
  - **(b) `[Unklare Passage HH:MM:SS]` als erzwungenes Ausgabeverhalten:** als
    `is_uncertain` markierte Passagen werden als solche ausgegeben; das Modell darf sie
    nicht auflösen/erfinden. *Testbar:* Transkript mit markierten Unsicherheiten → Summary
    enthält die Markierung und keinen erfundenen Ersatzinhalt.
  - **(c) Halluzinations-Regressionstest** (zusätzlich, angelehnt an Spike A
    `answer_key.md`): keine erfundene Falle (T1–T3), Kernfakten treu → CI-Gate
    (fixe Assertions auf verbotene Strings + Grounding-Prüfung).
  - Whisper ist beim Summary-Lauf entladen (RAM-Assertion).
> **Umsetzung in vier Schritten** (die Schrittbuchstaben unten sind die *Bau*-Reihenfolge,
> nicht die DoD-Punkte darüber): **(a)** Grounding-Tor + adversariale Verifikation ·
> **(b)** GBNF-gestützte Generierung + Chunking (map-reduce) · **(c)** Real-Lauf am echten
> Vorlesungstranskript · **(d)** UI-Einbindung. Konzept: `M6-grounding-konzept.md`.
>
> **(a) Das Tor** (`packages/domain/lib/src/grounding.dart`) — drei Schichten: Struktur
> (GBNF), Referenz-Gültigkeit, Inhaltsdeckung. Schicht 3a (Zahlen/Daten) prüft **nur die
> zitierten** Sätze; das Nachbarschaftsfenster (±1) gilt **ausschließlich** für die weiche
> Wortdeckung 3b — sonst könnte eine erfundene Zahl als belegt gelten, weil sie zufällig
> im Nachbarsatz steht. Schwelle 0,6 · Ablehnungsquote 30 %. Die **Negations-Lücke**
> (Wortlaut ≠ Sinn) steht als `GroundingDisclosure` **im Produkt**, nicht nur in der Doku.
>
> **(b) Erzwungene Ausgabe.** Grammatik statt Bitte: Eine Aussage **ohne** Quellenangabe
> ist syntaktisch nicht erzeugbar. `-j`/`-jf` (JSON-Schema) ist in dieser llama.cpp-Revision
> defekt → GBNF direkt. Der **Reduce-Schritt läuft durch dasselbe Tor** (er erzeugt neue
> Modellausgabe und wäre sonst die Hintertür). Chunk-lokale Satznummern werden **im Code**
> auf globale gehoben, nicht im Prompt — einem Modell ist kein Nummernversatz zuzutrauen.
>
> **Am echten Material gefundene Fehler (keiner davon an Fixtures sichtbar):**
> - Rohe Zeilenumbrüche im Textfeld → ungültiges JSON → **ganzer Abschnitt still
>   verloren**. Behoben in der Grammatik (`[^"\\\n\r\t]+`) *und* beim Parsen.
> - Das Modell schrieb Quellenverweise („(Sätze 4, 6, 7, 8)") **in den Aussagetext** —
>   die Ziffern galten dann als unbelegte Fakten und verwarfen die halbe Map-Ausgabe.
>   Ursache war der eigene Reduce-Prompt, der genau dieses Format vorführte.
> - **Token-Budget 3000 ohne Deckel → Wiederholungsschleife** (74 Aussagen aus 44 Sätzen),
>   danach erstickte der Reduce am eigenen Kontext. Behoben durch **strukturellen Deckel
>   in der Grammatik** (`{0,7}`, also max. 8 Aussagen je Lauf) — bewusst gesetzt und als
>   Absicht dokumentiert, im Unterschied zu einem versehentlichen Deckel.
> - Der Rückfall-Schutz feuerte falsch: 23 Aussagen zu 7 zu verdichten ist der **Zweck**
>   des Schritts, wurde aber als „zusammengefallen" gewertet. Maßstab ist jetzt, ob die
>   Verdichtung **erfindet** (Verwerfungsquote), nicht wie stark sie kürzt.
> - **Stiller Verlust sichtbar gemacht:** Die Grammatik erzwingt ≥1 Aussage, „null
>   Aussagen" kann daher keine ehrliche Antwort sein. Unbrauchbare/abgeschnittene Ausgabe
>   wird als **Fehlstelle** geführt (`isIncomplete`) statt als leeres Ergebnis; vollständig
>   erzeugte Aussagen werden gerettet, ohne dass die Markierung entfällt.
>
> **(c) Abnahme am echten Lauf** (echtes Vorlesungstranskript, echtes Qwen2.5-7B-Q4,
> CPU-only, 4 Abschnitte):
> - MAP 31 erzeugt / 23 angenommen → **Quote 25,8 %**; REDUCE 8 / 7 → **Quote 12,5 %**;
>   Endergebnis **7 belegte Aussagen**, Gesamtquote 12,5 %, nicht abgelehnt. ✅
> - **Alle 4 Abschnitte verarbeitet**, jeder Beleg im Bereich seines eigenen Abschnitts. ✅
> - Modell nach dem Lauf entladen (`withModel(ModelKind.llm)`). ✅
> - **Quoten getrennt ausgewiesen**: Eine hohe Reduce-Quote hieße nicht „Tor gut", sondern
>   „Verdichtung erfindet" — das wäre ein Befund, kein Haken.
> - Ausgangslage vor der Nachbesserung waren 3 Aussagen; **Aussagenzahl stieg, beide
>   Quoten sanken** → die dünne Ausbeute war **Unter-Anforderung, nicht Modellschwäche**.
>   Die Schwelle 0,6 blieb dabei unangetastet.
> - **Off-by-Chunk** wird bewusst **nicht** über den Real-Lauf behauptet: Bei map-reduce
>   zitiert ein Abschnitt fast immer innerhalb der eigenen Grenze, ein grüner Lauf könnte
>   die Umrechnung also nie beanspruchen. Belastbar ist die **Mutationsprobe**
>   (`toGlobalNumber` → Identität ⇒ beide Off-by-Chunk-Tests rot).
>
> **(d) UI-Einbindung** — zwei Zusagen, beide nur Anzeigen von bereits Vorhandenem:
> - **Fehlstellen sind sichtbar.** `SummaryRun.isIncomplete` endet nicht im Datenmodell,
>   sondern als Warnbanner mit den **betroffenen Satznummern** — sonst wäre der stille
>   Verlust bloß vom Parser in die Oberfläche verschoben. Zwei **Mutationsproben**:
>   Banner entfernt ⇒ genau die beiden Fehlstellen-Tests rot; Seite reicht die Fehlstellen
>   nicht durch ⇒ genau der Kopplungstest rot.
> - **Ein einziger Sprungpfad.** Transkript-Klick, Suchtreffer und Summary-Beleg laufen
>   über dieselbe Methode und damit über den `AudioLocator` (Invariante 4); eine zweite
>   Sprunglogik für die Zusammenfassung wäre genau die Stelle, an der die beiden
>   Zeitachsen wieder auseinanderliefen.
> - Nebenbefund: `SegmentAudioPlayer` startet libmpv jetzt **erst beim ersten Sprung** —
>   wer nur liest, sucht oder zusammenfasst, braucht keine Audio-Ausgabe.
>
> **(d) Abnahme am Real-Pfad** (`integration_test/summary_jump_test.dart`, ~4,5 min:
> echtes Audio → whisper.cpp `large-v3-turbo` → Qwen2.5-7B-Q4 → Klick → libmpv):
> - 6 echte Opus-Segmente à 95 s → **141 echte Sätze** → Zusammenfassung mit
>   **3 verdichteten Aussagen, 20 anklickbaren Belegen**, 1 verworfener Aussage
>   (sichtbar gezählt) und der Offenlegung der Prüftiefe. ✅
> - Klick auf einen Beleg in **Segment 2**: Player bei **108 690 ms Gesamtzeit /
>   13 690 ms Datei-Offset** — die Segmentgrenze wird korrekt umgerechnet. ✅
> - Modell nach dem Lauf entladen (`ModelManager.active == null`). ✅
> - **Akustische Gegenprobe statt „Hinhören":** Der Test schneidet die angesprungene
>   Stelle heraus und lässt sie **erneut von Whisper lesen** — **100 % Wortdeckung**
>   mit dem Quellsatz. Das ist überprüfbar und strenger als ein Höreindruck; es beweist,
>   dass der Klick zu dem Ton führt, auf den die Aussage sich beruft.
> - **Bewusst gewählt:** Der Beleg muss aus einem Segment **jenseits des ersten** stammen —
>   dort sind Gesamtzeit und Datei-Offset identisch, ein Fehler bliebe unsichtbar.
>
> **Ehrlich benannt:** 3 Aussagen für ~9,5 min Vorlesung sind knapp. Ursache ist der
> strukturelle Deckel (max. 8 Aussagen je Lauf) in Verbindung mit der Verdichtung — jede
> Aussage ist belegt und anklickbar, aber die Zusammenfassung ist **eine Kurzfassung, kein
> Skript**. Ob das für echtes Lernen reicht, entscheidet die Eigennutzung in M7.

## M7 — Export, Löschen & Daily-Use-Härtung
- **Ziel:** Export MD/JSON, **sicheres Projekt-Löschen** (Kap. 08); reale Eigennutzung über
  1–2 Wochen, Reibung/Bugs fixen; kleines lokales Diagnose-Panel (JIT Kap. 14).
- **Abhängigkeiten:** Kap. 08 · M4, M5, M6.
- **DoD (testbar):**
  - Export erzeugt gültiges MD **und** JSON (Schema-Check; JSON re-importierbar → identisch).
  - Löschen entfernt DB-Rows **und** Projekt-Ordner; anschließend keine Restreferenzen.
  - **Akzeptanz (Produkt-DoD):** Du nutzt EchoNote selbst regelmäßig für echte Vorlesungen
    und ziehst es dem bisherigen Vorgehen vor.
> **Leitsatz:** Das exportierte Dokument muss **ohne die App ehrlich sein**. Es verlässt das
> Programm, wird später gelesen und für bare Münze genommen — ein glattgebügelter Export
> wäre die bequemste Stelle, an der das Anti-Halluzinations-Versprechen still verloren geht.
>
> **Vorarbeit, ohne die der Export nichts zu zeigen hätte (Schema v5):** Bis v4 lag in
> `summaries.content` nur Fließtext; die Belegkette existierte allein zur Laufzeit. Seit M7
> wird die Zusammenfassung **relational** gespeichert — `summary_claims`,
> `summary_claim_sources`, `summary_rejections`, `summary_gaps`.
> *Bewusst nicht als JSON-Blob:* Als Blob läge die Belegkette außerhalb jeder
> Fremdschlüsselprüfung, ein gelöschter Satz hinterließe eine Aussage, die auf ein Phantom
> zeigt — genau die Waisenklasse, die M5.5 beseitigt hat.
>
> **Neue Invariante mit Trigger:** Verschwindet ein zitierter Satz, fällt die **Aussage
> selbst**, nicht nur die Belegzeile. Geprüft wurde gegen genau diese Satzmenge; mit einem
> Rest davon sähe die Aussage unverändert belegt aus, wäre es aber nicht.
> *Mutationsprobe:* Trigger entschärft ⇒ genau die zwei zugehörigen Tests rot.
>
> **Domain-Vertrag nachgezogen (Punkt 4):** `SummaryEngine` war Stub, weil der damalige
> `Summary`-Typ nur Fließtext trug — die Oberfläche sprach in M6 deshalb direkt mit dem
> Summarizer. Jetzt trägt `Summary` das geprüfte Ergebnis (Aussagen mit Quellsätzen,
> verworfene Aussagen, Fehlstellen, Disclosure); App **und** Export gehen durch den Vertrag.
> Nebeneffekt: Die Zusammenfassung überlebt den Programmstart — ein 7B-Lauf für ein
> Ergebnis, das schon in der Datenbank steht, wäre reine Wartezeit.
>
> **Abnahme Export (gemessen, real):**
> - Markdown und JSON entstehen aus **derselben** Sammelstruktur (`ExportBundle`). Zwei
>   getrennte Pfade wären die Stelle, an der ein Format still etwas verliert. ✅
> - Im Dokument stehen: Disclosure ganz oben, **Beleg je Aussage mit Zeitmarke UND
>   Wortlaut** (ein bloßer Anker wäre außerhalb des Programms wertlos), geerbte
>   Unsicherheit, `[Unklare Passage HH:MM:SS]` im Transkript, verworfene Aussagen **mit
>   Grund**. ✅
> - **Unvollständigkeit steht VOR den Aussagen**, nicht als Fußnote — ein Hinweis am Ende
>   käme zu spät, die Datei wäre vorher als vollständig gelesen. ✅
> - **Golden-Datei** (`packages/export/test/golden/export_beispiel.md`): von Hand gelesene
>   Fassung, damit eine Formatänderung auffällt statt sich einzuschleichen. ✅
> - **JSON verlustfrei:** `bundleFromJson` liest zurück; die Belegkette inkl. `audio_ref`
>   übersteht den Weg durch die Datei. Der Rückweg existiert, damit „verlustfrei" prüfbar
>   ist statt behauptet. ✅
> - **Mutationsprobe:** Disclosure und Unsicherheitsmarke aus dem Renderer entfernt ⇒ genau
>   die zugehörigen Tests + Golden rot. ✅
> - **Real an der echten App** (`integration_test/export_erase_test.dart`): Klick im Menü →
>   echter Exporter → echte Datei-DB → Datei auf der Platte; Inhalt anschließend **gelesen**,
>   nicht nur assertiert. ✅
>
> **Abnahme Löschen (gemessen, real):**
> - Bestätigung **mit Zahlen** (Aufnahmen, Sätze, Zusammenfassungen, Audiodateien + MB) und
>   dem Wortlaut „**im Programm** gelöscht" — nicht „überall". ✅
> - Nach dem Löschen: alle Kindtabellen **und** beide Suchindizes leer, Suche findet nichts,
>   Audiodatei entfernt, **Exportdatei bleibt**. Gegen die echte Datei-DB geprüft. ✅
> - **Teilfehler wird gemeldet, nicht verschwiegen:** Bei schreibgeschütztem Ordner meldet
>   der Bericht die verbliebene Datei namentlich — ein stiller Teilerfolg wäre bei einer
>   Löschfunktion die gefährlichste Meldung. ✅
> - Die Datenlogik wurde **nicht nachgebaut**: `LocalProjectEraser` ruft
>   `ProjectRepository.delete` und überlässt Cascade und Trigger der Datenbank. Ein zweiter
>   Löschpfad in Dart wäre die Stelle, an der ein neuer Index eines Tages vergessen würde.
>
> **Nebenbefund:** Zeitformat und `[Unklare Passage]`-Marke liegen jetzt in `domain`
> (`src/timecode.dart`). Zwei Fassungen — eine für die App, eine für den Export — wären
> auseinandergelaufen, ohne dass es jemandem auffällt.
>
> **Offen aus dem Ziel:** Das Diagnose-Panel (JIT Kap. 14) und die Akzeptanz durch reale
> Eigennutzung über 1–2 Wochen stehen noch aus; letztere ist Nutzung, keine Programmierung.

## M8 — Aufnahme-UI (nachgezogen)
- **Ziel:** Der Startknopf für die seit M2 fertige Aufnahme-Engine. Kein neues Risiko —
  Verdrahtung, plus der Weg dorthin (Projekt anlegen).
- **Abhängigkeiten:** Kap. 08 · M2, M7.
- **DoD (testbar):**
  - Aufnahme starten/pausieren/beenden; sichtbarer Aufnahmeindikator (Kap. 08).
  - Fertige Segmente entstehen als **Datei UND Datensatz** der richtigen Aufnahme.
  - Real-Path: einmal an echtem Mikrofon aufnehmen, Segmente prüfen.
> **Zwei Fehler, die erst die Oberfläche sichtbar machte** — beide lagen seit M2 im Code
> und waren an Unit-Tests nicht zu sehen:
> - **Die DI verdrahtete die Steuerung ohne `recordingId`.** Die Engine persistiert
>   Segmente nur, wenn sie eine Aufnahme kennt (`_persist` steigt sonst aus). Die Aufnahme
>   wäre also **auf der Platte entstanden und in der Datenbank unsichtbar geblieben** —
>   kein Absturz, kein Fehler, nur nichts zu sehen.
> - **Alle Aufnahmen teilten sich einen Audio-Ordner.** Die Segmentnummerierung beginnt je
>   Aufnahme bei 1: Die zweite Aufnahme hätte `part_0001.opus` der ersten **überschrieben**.
>   In M2 fiel das nie auf, weil dort immer ein frischer Ordner benutzt wurde.
>   Behoben durch `audioDirFor(recordingId)` — ein Ordner je Aufnahme.
>
> **Folge daraus für Invariante 3:** Mit eigenem Ordner je Aufnahme genügt das
> `recoverPending()` **einer** Steuerung nicht mehr. Nach einem Absturz startet der Nutzer
> die App neu und legt nie wieder eine Aufnahme mit derselben ID an — niemand schaut je
> wieder in diesen Ordner. Deshalb scannt `recoverPendingRecordingsProvider` beim Start
> **alle** Aufnahmeordner und stellt jeden unter **seiner eigenen** Aufnahme-ID wieder her.
> Die Segmente einer abgestürzten Sitzung der nächsten Aufnahme zuzuschlagen (so verhielt
> sich der gemeinsame Ordner) hätte eine erfundene Zeitachse ergeben. Das Ergebnis wird
> dem Nutzer **gesagt**; eine stille Rettung wäre kaum besser als keine.
>
> **Mutationsprobe — und ihr eigentlicher Ertrag:** Der erste Anlauf, den Ordner-Fehler
> nachzuweisen, war **blind**: Der Test sammelte Dateipfade in einer Menge und prüfte, dass
> die Dateien existieren. Bei geteiltem Ordner existierten sie ja — nur mit dem Inhalt der
> zweiten Aufnahme. Mit zurückgedrehtem Fix blieb der Test grün. Erst die Prüfung auf
> **Überschneidung der Pfadmengen zweier Aufnahmen** wird rot. (Der Fix wurde danach
> wiederhergestellt und der Test ist grün.)
>
> **Abnahme (gemessen, real):**
> - **Echtes Mikrofon** (`integration_test/recording_test.dart`, PulseAudio-Standardgerät →
>   ffmpeg → Scratch → Opus → Datenbank): **3 Segmente, ~14 KB Opus** in 8 s bei
>   3-s-Segmenten. ✅
> - Deterministischer Lauf: Segmente als Datei und Datensatz, jede in ihrem Ordner,
>   Status `pending` für die Warteschlange, Dauer aus den **geschriebenen** Segmenten
>   (nicht aus der Stoppuhr der Oberfläche). ✅
> - Wiederherstellung: liegengebliebenes Scratch wird beim Start gefunden, der **richtigen**
>   Aufnahme zugeordnet, leeres Scratch erzeugt keine Geisteraufnahme. ✅
>
> **Zunächst bewusst nicht automatisch:** Der Stopp startete **keine** Transkription — sie
> belegt das Whisper-Modell und dauert auf dem FLOOR. *(Mit M10 umgekehrt: Sie startet
> automatisch, bleibt aber aufschiebbar. Der erste echte Gebrauch zeigte, dass der
> Normalfall „ich will lesen, was ich aufgenommen habe" ist — die Entscheidung des Nutzers
> bleibt erhalten, sie ist nur nicht mehr die Voreinstellung.)*
>
> **Mitgeliefert, weil sonst unerreichbar:** „Neues Projekt" — ohne Projekt gibt es keine
> Aufnahme, und bis M7 legte kein Weg in der App je eines an.

---

## M9 — Lauf-Indikator und Diagnose-Panel (aus dem echten Gebrauch)

- **Ziel:** Sichtbar machen, was läuft und was ankommt. Nicht neue Funktion, sondern das
  Schließen einer Lücke, die der erste echte Gebrauch aufgerissen hat.
- **Anlass:** `docs/BEFUND-transkript-anzeige.md` — eine 9-Minuten-Aufnahme wurde
  vollständig transkribiert (102 Sätze in der Datenbank) und **nie angezeigt**.
- **Abhängigkeiten:** M3, M4, M8.

> **Die Wurzel war nicht das eine kaputte `ref.invalidate`.** Der Laufzustand lag im
> Seiten-State. Damit war **jeder** Seitenwechsel während eines minutenlangen Laufs eine
> Bruchstelle: Die Fortsetzung nach `await` lief gegen ein entsorgtes Widget, warf, und
> weder Auffrischung noch Fertig-Meldung erreichten je den Nutzer. Eine Reparatur genau
> dieser Zeile hätte den nächsten Seitenwechsel wieder getroffen.
>
> **Behoben durch Verlagerung, nicht durch Absicherung:** `transcriptionRunProvider`
> (ein `Notifier` im Provider-Container) hält den Lauf. Er überlebt jeden Seitenwechsel,
> wartet selbst auf das Ergebnis und frischt selbst auf. Das Widget zeigt nur noch an.
>
> **Drei Punkte, die zusammengehören:**
> 1. **Der Indikator überlebt den Seitenwechsel** und steht in der Leiste **jeder** Seite,
>    von der aus man weggehen kann. Angezeigt wird die **verstrichene Zeit** — die einzige
>    ehrliche Angabe, weil whisper.cpp innerhalb eines Segments nichts meldet. Ein
>    Fortschrittsbalken wäre erfunden.
> 2. **Die Fertig-Meldung wartet.** Sie bleibt stehen, bis sie angetippt wird. Die alte
>    Snackbar verschwand nach Sekunden — wer in der Zwischenzeit woanders war, erfuhr nie,
>    dass der Lauf durch war.
> 3. **Aufgefrischt wird für ALLE Aufnahmen des Laufs.** `queue.drain()` arbeitet global;
>    nur die geöffnete Aufnahme aufzufrischen ließ die übrigen Transkripte bis zum Neustart
>    unsichtbar. `QueueRunResult.affectedRecordings` nennt sie, bewusst einschließlich der
>    fehlgeschlagenen Segmente — auch deren Zustand hat sich geändert.
>
> Dazu `autoDispose` auf `transcriptProvider` als zweiter Riegel: Ohne ihn blieb ein einmal
> gelesenes **leeres** Ergebnis für die gesamte Programmlaufzeit im Cache.

> **Diagnose-Panel (Punkt 3) — misst, justiert nicht.** Die Anzeige beantwortet die Frage,
> die sich beim Benutzen wirklich stellt: „Warum ist da so wenig Text?" Sie trennt dazu
> **hineingegangenes Audio** von **erkannter Sprache** und nennt den Anteil, dazu Segmente
> nach Zustand, Segmente ohne einen einzigen Satz, Sätze, unsichere Sätze, Modell,
> Fehlversuche und den letzten Lauf mit Dauer.
>
> Gerechnet wird aus der **Datenbank**, nicht aus dem Gedächtnis der Sitzung — die Frage
> stellt sich auch Tage später. Unter einem Fünftel Sprachanteil erscheint ein Hinweis, der
> **beide** Fehlerrichtungen nennt: Die Schwelle zu lockern holt Leises zurück und lässt
> Phantomtext auf Stille wieder zu, gegen den sie in M3 eingebaut wurde. **Die VAD-Schwelle
> wurde in diesem Schritt nicht angefasst.** Das ist ein eigener Schritt und muss an echtem
> Material beide Richtungen messen (Befund: Flüstern **−56,5 dB** wird gefiltert,
> Dokumentation **−47,3 dB** kommt durch; mit VAD 4 Fragmente, ohne VAD 17 Sätze).

> **Mutationsproben (alle rot, danach zurückgesetzt):**
> - nur die erste betroffene Aufnahme auffrischen → „ein Lauf frischt ALLE beteiligten
>   Aufnahmen auf" rot
> - gar nicht auffrischen → zusätzlich „das Ergebnis erreicht die geöffnete Seite ohne
>   Zutun" rot
> - Indikator aus der Projektübersicht entfernen → „starten, WÄHREND des Laufs weggehen"
>   rot
> - Warnung fest auf `false` → Warnungstest rot; Sprachdauer nicht messen → vier Tests rot

> **Abnahme (gemessen, real — `integration_test/transcription_run_test.dart -d linux`,
> echtes whisper.cpp mit `large-v3-turbo` auf echtem Audio):**
> - Lauf über zwei Aufnahmen: **14 s**, 2 Segmente, 0 Fehler, betroffene Aufnahmen `r1, r2`. ✅
> - Während des Laufs zurück zur Übersicht: Indikator **sichtbar weiterlaufend**. ✅
> - Danach **beide** Transkripte da — ohne Neustart, auch das der zweiten Aufnahme. ✅
> - Diagnose an echten Zahlen: 1 Segment rein, 1 transkribiert, 0 ohne Sprache,
>   Audio 8000 ms, **Sprache 6220 ms (78 %)**, 2 Sätze, Modell `whisper-large-v3-turbo`. ✅

---

## M10 — Automatische Transkription nach dem Aufnahme-Ende

- **Ziel:** Nach dem Beenden einer Aufnahme läuft die Transkription von selbst an —
  aufschiebbar, nicht erzwungen. Der Knopf im Transkript bleibt für alles andere.
- **Abhängigkeiten:** M8, M9.

> **Vorher geprüft, nicht angenommen — und der Befund war negativ:** Eine zweite Aufnahme,
> die endet, während die erste noch transkribiert wird, wäre **still liegengeblieben**.
> Zwei unabhängige Gründe:
> 1. `TranscriptionRunController.start()` stieg bei laufendem Lauf aus — keine Einreihung,
>    keine Anzeige.
> 2. `queue.drain()` liest die offenen Segmente **einmal** zu Beginn. Was danach fertig
>    wird, ist im laufenden Durchgang nicht enthalten.
>
> Kein Absturz, kein Datenverlust (die Segmente bleiben `pending` — das leistet M3), aber
> das Transkript wäre nicht da gewesen. Dieselbe Fehlerklasse wie im Befund zur Anzeige.
>
> **Behoben durch Durchgänge statt eines Durchlaufs:** Nach jedem `drain()` sieht der Lauf
> nach und macht weiter, solange Segmente auftauchen, die er noch nicht angefasst hat.
> Das terminiert, weil ein dauerhaft scheiterndes Segment (Retry-Politik aus M3 setzt es
> zurück auf `pending`) als bearbeitet gilt — sonst drehte sich der Lauf endlos um dieselbe
> kaputte Datei. Ein Startwunsch **während** des Laufs beginnt keinen zweiten Lauf, sondern
> sichert einen weiteren Durchgang zu (`_followUp`) — das schließt das Fenster zwischen der
> letzten Nachschau und dem Ende des Durchgangs.
>
> **Warum überhaupt eine Frist (`autoStartDelay`, 10 s):** Ohne sie gäbe es kein
> Aufschieben. Läuft whisper.cpp erst, ist der Lauf nicht mehr sauber abzubrechen — ein
> Kill mitten im Segment wäre die einzige Möglichkeit. Die Frist ist damit nicht Bedenkzeit,
> sondern die technische Voraussetzung dafür, dass „Später" überhaupt etwas bedeuten kann.
>
> **Die Frist gehört nicht auf die Aufnahmeseite** — wer nach dem Stoppen sofort
> weiterblättert, nähme sie sonst mit ins Nichts (Invariante 7, eine Ebene früher). Sie
> liegt im Run-Controller und wird an zwei Stellen angezeigt: in der Leiste (überall
> erreichbar) und auf der Aufnahmeseite (dort schaut man hin). Zwei Ansichten **eines**
> Zustands, nicht zwei Mechanismen.
>
> **„Später" ist ehrlich benannt:** Aufgeschoben ist der **Start**, nicht die Arbeit. Die
> Segmente bleiben offen und werden vom nächsten Lauf mitgenommen — auch von dem, den die
> nächste Aufnahme auslöst. Eine echte Ausnahme („diese Aufnahme nie") bräuchte einen
> Vermerk je Aufnahme; der Drain arbeitet bewusst global.
>
> **Kein Segment, kein Lauf:** Endet eine Aufnahme ohne abgeschlossenes Segment, wird nichts
> geplant — ein Whisper-Start ohne Material wäre nur Wartezeit.

> **Mutationsproben (alle rot, danach zurückgesetzt):**
> - kein zweiter Durchgang (Zustand vor M10) → „eine Aufnahme, die WÄHREND des Laufs endet"
>   rot
> - Nachfass-Merker ignoriert → „auch das Segment, das ERST NACH der letzten Nachschau
>   fertig wird" rot
> - Aufnahme-Ende während des Laufs verschluckt → derselbe Test rot
>
> Der Merker war beim ersten Anlauf **ungeprüft**: Die Probe blieb grün, weil kein Test das
> schmale Fenster traf. Nachgezogen mit einer Repository-Hülle, die genau diesen Wettlauf
> herstellt (das Segment wird fertig, nachdem `pending()` leer zurückkam).

> **Abnahme (gemessen, real — `integration_test/transcription_run_test.dart -d linux`,
> echtes Mikrofon, echtes whisper.cpp):** Zwei Aufnahmen à 5 s kurz hintereinander beendet,
> Phasenfolge **`geplant → läuft → läuft → fertig`**: eine Frist, zwei Durchgänge, **ein**
> Lauf. Beide Aufnahmen vollständig auf `transcribed`, `affectedRecordings` enthält beide,
> der manuelle Knopf wurde nie angefasst. ✅

---

## M11 — Aufnahmen verwalten

Drei Aktionen im selben Kontextmenü einer Aufnahme, nach steigendem Risiko:
**(a) Umbenennen · (b) Löschen · (c) In anderes Projekt verschieben.**

### M11 (a) — Umbenennen ✅

- **Ziel:** Der kleinste Eingriff, zugleich der Nachweis, dass das Kontextmenü je Aufnahme
  trägt, bevor Löschen und Verschieben hineinkommen.
- **Abhängigkeiten:** M7 (Projektmenü als Vorbild), M8.

> **Keine Schema-Migration nötig — geprüft, nicht angenommen.** `recordings.title` existiert
> seit Schema v1 als `NOT NULL`-Spalte (`echonote_database.dart:35`) und wird beim Anlegen
> mit dem Zeitstempel-Vorgabenamen gefüllt. Umbenennen ist deshalb ein `UPDATE` auf eine
> vorhandene Spalte; alte Aufnahmen tragen ihren Zeitstempelnamen ohnehin schon. Eine
> zweite Spalte „Anzeigename" neben `title` wäre eine Verdopplung ohne Gewinn.

> **Die Trennung, um die es eigentlich geht:** Der Name ist **Beschriftung**, die ID ist der
> **Speicherort**. Der Ordner heißt nach der ID (`audioDirFor`), Segmente tragen absolute
> Pfade, `audio_ref` verweist auf Segmente. Umbenennen fasst deshalb **keine Datei** an.
> Wäre der Name Teil des Speicherorts, machte jeder Tippfehler das Audio unauffindbar —
> und die Belegkette der Zusammenfassung gleich mit. Der Dialog sagt das dem Nutzer auch,
> statt es nur zu wissen.

> **`Recording.copyWith` als Einstieg, nicht als Beiwerk:** `upsert` schreibt die **ganze**
> Zeile. Umbenennen und Verschieben ändern je ein Feld und mussten die Entität bisher von
> Hand neu zusammensetzen — ein dabei vergessenes Feld ist nicht „unverändert", sondern
> **gelöscht**. `finishRecordingProvider` war genau so gebaut und ist mit umgestellt.
> `endedAt` lässt sich bewusst nicht auf `null` zurücksetzen: Eine beendete Aufnahme wird
> nicht wieder unbeendet.

> **Leerer Name ≠ Abbruch.** Abbrechen liefert `null` und ändert nichts; ein geleertes Feld
> liefert den leeren String und setzt auf den Vorgabenamen zurück (`defaultRecordingTitle`,
> eine Quelle für Anlegen und Rückfall). Eine unbeschriftete Zeile wäre in der Liste nicht
> zuzuordnen — und `title` ist `NOT NULL`.

> **Mutationsproben (alle rot, danach zurückgesetzt):**
> - `copyWith` verliert `durationMs` → 2 Domain-Tests + „Name überlebt neue DB-Verbindung" rot
> - leerer Name wird gespeichert → „fällt auf den Zeitstempel-Standard zurück" rot
> - Abbruch verhält sich wie leerer Name → „Abbrechen ist nicht dasselbe" rot
> - Kontextmenü an der Aufnahme entfernt → 5 Tests rot
>
> (Ein erster Anlauf für die dritte Probe erzeugte nur einen Compilerfehler statt eines
> roten Tests und zählte nicht; wiederholt in einer übersetzbaren Fassung.)

> **Abnahme (real, `integration_test/rename_recording_test.dart -d linux`):**
> - Umbenennen über das Kontextmenü, dann **App neu aufgebaut** (neuer Container, neue
>   DB-Verbindung = Programmneustart): Name steht noch, Vorgabename ist weg. ✅
> - Audio unverändert unter `audio/rec-1753999000/` (24 176 Bytes), **kein** Ordner
>   umbenannt oder neu angelegt. ✅
> - Danach Transkript, Suche (`Zeitquantum`) und Klick-Sprung an die Originalstelle
>   unverändert — mit echter Opus-Datei und libmpv. ✅

### M11 (b) — Löschen ✅

- **Ziel:** Eine einzelne Aufnahme entfernen — dieselbe kaskadierende Löschlogik wie beim
  Projekt (M5.5/M7), eine Ebene tiefer gezogen. **Kein zweiter Löschpfad.**
- **Abhängigkeiten:** M5.5, M7, M11a.

> **Was geerbt wird statt nachgebaut:** `RecordingRepository.delete` ist ein nacktes
> `DELETE` auf `recordings`. Die Kette darunter leistet die Datenbank: `ON DELETE CASCADE`
> über Segmente → Sätze → Zusammenfassung → Belegkette (`summary_claims`,
> `summary_claim_sources`, `summary_rejections`, `summary_gaps`), und der Trigger
> `sentences_ad_fts` verlängert den Cascade in **beide** Suchindizes. Ein in Dart
> nachgebauter Löschpfad wäre die Stelle, an der eines Tages ein neuer Index vergessen
> würde.

> **Reihenfolge wie beim Projekt: erst Dateien, dann Datenbank.** Scheitert eine Datei,
> stehen die Datensätze noch — die Aufnahme bleibt sichtbar und der Versuch wiederholbar.
> Andersherum bliebe eine **unsichtbare** Datei zurück. Bei einer Datenschutzfunktion ist
> der sichtbare Rest der bessere Fehlerfall. Fehlgeschlagene Dateien werden **namentlich**
> gemeldet, nicht als Erfolg verbucht.

> **Der Ordner der Aufnahme fällt mit — und das ist keine Ordnungsliebe:** Beim
> Programmstart durchsucht die Wiederherstellung **alle** Ordner unter `audio/` nach
> liegengebliebenem Scratch (Invariante 3). Bliebe `audio/rec-<id>/` mit einem `.pcm`
> darin stehen, versuchte sie beim nächsten Start, Segmente für eine gelöschte Aufnahme zu
> retten. Rekursiv gelöscht wird nur ein Ordner, dessen Name auch der Aufnahme-ID
> entspricht — Sicherung gegen den teuersten denkbaren Tippfehler.

> **Die neue Naht: Löschen, während ein Transkriptionslauf die Aufnahme verarbeitet.**
> Geprüft, nicht angenommen. `drain()` liest die offenen Segmente einmal zu Beginn und
> arbeitet danach auf dieser Liste — ein mittendrin gelöschtes Segment steht dort noch.
> Verhalten:
> - Die Queue schreibt Segmentzustand und Sätze zurück. Diese Schreibvorgänge sind
>   `insertOnConflictUpdate` — **ohne Fremdschlüssel legten sie die gelöschte Zeile wieder
>   an**, als Waise ohne Aufnahme: unsichtbar in der Oberfläche, unauffindbar für jedes
>   spätere Löschen. Mit `PRAGMA foreign_keys = ON` scheitern sie stattdessen, das Segment
>   bleibt weg.
> - Der Lauf läuft **zu Ende** und zählt das gelöschte Segment als Fehler. Kein Absturz,
>   keine hängende Modell-Sperre, kein Datenrest. Die anderen Aufnahmen des Laufs werden
>   normal fertig.
> - Weil eine „1 Fehler"-Bilanz sonst rätselhaft wäre, sagt der Bestätigungsdialog es
>   vorher, wenn gerade ein Lauf aktiv ist.

> **Mutationsproben (alle rot, danach zurückgesetzt):**
> - FTS-Trigger entschärft → Index-Rest überlebt, 2 Tests rot
> - `PRAGMA foreign_keys = OFF` → das gelöschte Segment **kehrt zurück**, 3 Tests rot
>   (darunter genau der Naht-Test)
> - Ordner der Aufnahme bleibt stehen → 1 Test rot

> **Abnahme (real, `integration_test/delete_recording_test.dart -d linux`):** Zwei
> vollständige Aufnahmen im selben Projekt (echte Opus-Datei, Transkript, Zusammenfassung
> samt Belegkette), eine davon per Klick gelöscht. Danach: alle zehn geprüften Tabellen
> inklusive beider Suchindizes bei genau **1** Zeile, `Zeitquantum` nicht mehr auffindbar,
> `Halbleiter` weiterhin, Datei **und** Ordner der gelöschten Aufnahme weg, die andere mit
> 23 779 Bytes unberührt. ✅

### M11 (c) — In anderes Projekt verschieben ✅

- **Ziel:** Eine Aufnahme aus einem Projekt herauslösen und in ein anderes hängen —
  per Kontextmenü **und** per Ziehen.
- **Abhängigkeiten:** M11a (Kontextmenü), M11b.

> **Vorab geklärt, weil davon der Zuschnitt abhing: Es müssen keine Dateien umkopiert
> werden.** Drei Stellen wurden dafür nachgesehen:
> 1. **Speicherort:** `audioDirFor(id)` = `<storageDir>/audio/<recordingId>` — das Projekt
>    kommt im Pfad nicht vor. `Project.storagePath` wird beim Anlegen auf den globalen
>    Speicherort gesetzt und **nirgends** zur Pfadauflösung benutzt.
> 2. **Schema:** `project_id` existiert genau einmal, auf `recordings`. Segmente, Sätze,
>    Zusammenfassung und die ganze Belegkette hängen an der Aufnahme- bzw. Satz-ID.
> 3. **Suche:** Die FTS-Tabellen führen nur `sentence_id` und `text`; `search()` verbindet
>    sie über `sentences` und filtert **nirgends** nach Projekt. Die Suche ist global —
>    beim Verschieben ist an den Indizes also **nichts** nachzuziehen.
>
> Verschieben ist damit ein Feld-Update. Ein Verschieben, das Dateien umkopierte, müsste
> anschließend die Segmentpfade nachziehen — und jeder dabei übersehene Pfad wäre ein
> Beleg, der ins Leere zeigt.

> **Zwei Oberflächen, eine Aktion.** Ziehen ist schneller, das Menü verlässlicher (bei
> vielen Projekten wird Ziehen fummelig). Beide laufen durch dieselbe Funktion, damit
> Rückmeldung und Auffrischen nicht auseinanderlaufen. Aufgefrischt werden **beide**
> Projektlisten — nur das Ziel aufzufrischen ließe die Aufnahme im Quellprojekt stehen,
> sichtbar an zwei Orten, obwohl sie nur an einem ist.

> **Die Naht mit dem laufenden Lauf ist hier harmlos — geprüft:** Die Queue schreibt
> Segmentzustände und Sätze, **nie** die Aufnahmezeile. Ein laufender Lauf kann die
> Zuordnung deshalb nicht überschreiben, und das Verschieben stört ihn nicht: Der Lauf
> wird fertig, das Segment transkribiert, die neue Zuordnung hält.

> **Mutationsproben (alle rot, danach zurückgesetzt):**
> - `project_id`-Update weggelassen → 5 Tests rot
> - nur das Zielprojekt aufgefrischt → beide Oberflächen-Tests rot
> - Ablage auf das eigene Projekt erlaubt → Hervorhebungstest rot
>
> Die dritte Probe blieb im ersten Anlauf **grün**: Die Sperre ist rein visuell, weil das
> Verschieben auf dasselbe Projekt ohnehin als No-Op abgefangen wird. Erst ein Test auf die
> tatsächliche Wirkung (leuchtet die Ablagefläche auf?) macht sie prüfbar — sonst
> signalisierte eine Fläche „ich nehme das an" und täte nichts.

> **Abnahme (real, `integration_test/move_recording_test.dart -d linux`):** Aufnahme mit
> echter Opus-Datei, Transkript, Zusammenfassung und Belegkette **per Ziehen** verschoben.
> Danach: im Zielprojekt sichtbar, im Quellprojekt weg, Transkript und Suche unverändert,
> Klick-Sprung an die belegte Stelle ausgeführt, Beleg weiterhin bei 1500 ms — und die
> Platte **Byte für Byte identisch** (1 Datei, 24 176 Bytes, gleicher Pfad). ✅

---

## M12 — GPU-Transkription (Beschleuniger als Wert)

- **Ziel:** Auf Rechnern mit NVIDIA-GPU deutlich schneller transkribieren, auf allen
  anderen **exakt wie bisher**. Der FLOOR bleibt unangetastet.
- **Grundlage:** `docs/architecture/GPU-TRANSKRIPTION.md` (gemessene Sondierung).
- **Abhängigkeiten:** M3, M9.

> **Gebaut als allgemeine Binärauswahl, nicht als GPU-Sonderfall.** `RuntimeProfile`
> (`domain`) sagt, *womit* gerechnet wird: welches Whisper-Binary und welcher
> `Accelerator`. Dieselbe Wahl trennt später CPU-Windows von CUDA-Windows
> (`WINDOWS-PORTABILITAET.md`, E1/E4) und könnte Vulkan aufnehmen. Ein `if (gpu)` wäre
> beim zweiten Mal noch einmal zu bauen gewesen.

> **Die kritische Zusage ist nicht Tempo, sondern Startfähigkeit.** Ein CUDA-Binary ist
> gegen `libcudart`/`libcublas` gelinkt und startet ohne CUDA-Laufzeit **gar nicht** —
> der Prozess scheitert am dynamischen Linken, bevor eine Zeile Code läuft (gemessen,
> GPU-Sondierung 3.3). Wählt die Erkennung falsch, transkribiert die App auf einer
> FLOOR-Maschine **überhaupt nicht**. Deshalb lautet die entscheidende Frage nicht
> „gibt es eine GPU?", sondern **„startet dieses Binary hier?"** — beantwortet, indem es
> mit `--help` gestartet wird. Ob dann auch eine GPU gefunden wird, klärt whisper.cpp
> selbst und fällt intern sauber auf CPU zurück.
>
> Reihenfolge der Erkennung: CUDA-Binary konfiguriert? → Datei vorhanden? → startet es?
> Dreimal ja ⇒ `cuda`, sonst `cpuOnly`. Jeder Ausgang trägt einen **Grund** mit
> (`RuntimeProfile.reason`), der im Diagnose-Panel steht.

> **`-ng` ist die zweite Hälfte der Zusage.** `cpuOnly` erzeugt es **immer** — auch für
> das CPU-Binary, wo es folgenlos ist. Grund: `use gpu` steht in whisper.cpp per
> Voreinstellung auf 1; ohne das Flag wäre „CPU-only" eine Hoffnung. Mit
> `ECHONOTE_FORCE_CPU=1` (bzw. `EchoNoteConfig.forceCpu`) bleiben FLOOR-Messungen auf
> dieser Maschine ehrlich messbar (O2 der Windows-Landkarte).

> **Invariante 1 auf der GPU — geprüft, unverändert gültig:** Das LLM bleibt CPU-only
> (`-ngl 0` in `llama_runner.dart:56`, bewusst nicht angefasst). Whisper auf der GPU
> belegt ~2,4 GB **VRAM**, das 7B-Modell ~7,5 GB **RAM** — sie konkurrieren also nicht
> mehr um dieselbe Ressource, und der RAM-Druck sinkt sogar. Die Modell-Sperre
> serialisiert weiterhin beide Läufe; sie wird durch die Beschleunigerwahl nicht
> umgangen. **Offen bleibt:** `readMemory()` liest `/proc` und misst RAM, nicht VRAM.
> Eine VRAM-Messung wird erst gebraucht, wenn auch das LLM auf die GPU soll — dann ist
> die Invariante neu zu belegen.

> **Mutationsproben (alle rot, danach zurückgesetzt):**
> - Startprüfung übersprungen → CUDA würde auf einer Nicht-NVIDIA-Maschine gewählt:
>   **2 Tests rot** (genau der FLOOR-Bruch-Fall)
> - `-ng` entfällt → „cpuOnly erzeugt -ng" rot
> - `forceCpu` wirkungslos → Messschalter-Test rot

> **Abnahme (real, auf dieser Maschine, RTX 4080):**
> - Erkennung wählt das CUDA-Binary: `GPU (CUDA) — CUDA-Binary startfähig`. ✅
> - Beide Wege durch die **echte DI** über echtes Audio (20 s):
>   GPU **1 059 ms**, erzwungene CPU **7 781 ms** — Faktor **7,3** auf dem kurzen
>   Ausschnitt (auf 10 min: Faktor 21, RTF 0,0162 gegen 0,335). Beide liefern
>   3 Sätze. ✅
> - FLOOR-Simulation (Startprüfung schlägt fehl): CPU-Binary, `cpuOnly`. ✅
> - Der Runner bekommt Binary **und** Beschleuniger aus dem Profil; die Guardrails
>   (`-nth`, `-lpt`, `-et`, `-ml`, `-sow`, `--vad`) sind zwischen CPU und GPU
>   **identisch** — geprüft. ✅

---

## Abhängigkeitsgraph (kurz)
```
M0 ─┬─ M1 ─┬─ M2 ── M3 ─┬─ M4 ── M5 ─┐
    │      │            └─ M6 ───────┼─ M7
    └──────┘                         │
```

## Empfehlung: Baureihenfolge & erstes „echtes" Modul
**M0 → M1 → M2 zuerst, mit M2 (Audio-Engine) als priorisiertem Risiko-Modul.**

Begründung:
- **M0/M1 sind Fundament** (Verträge + Speicher) und billig — ohne sie schwebt alles.
- **M2 trägt das einzige noch nicht gespikte Kernrisiko:** die crash-sichere Langzeit-
  Aufnahme. Spikes A/B/C haben LLM-Treue, ASR-Qualität und Sidecar geklärt — **nicht** die
  Aufnahme-Robustheit. Alles Downstream (M3–M7) hängt an verlässlichen Segmenten; ein
  Aufnahme-Datenverlust ist der teuerste denkbare Fehler (Prinzip „Zuverlässigkeit").
- Nach M0–M3 existiert die **erste durchgehende vertikale Scheibe** (aufnehmen →
  transkribieren → lesen), an der sich der reale Nutzen früh zeigt.

Konkret vorgeschlagener Start: **M0 + M1 in einem Zug**, dann **M2 mit dem Kill-Test als
Abnahme** — das validiert die Aufnahme-Robustheit als Erstes am echten Code.
