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

## M7 — Export, Löschen & Daily-Use-Härtung
- **Ziel:** Export MD/JSON, **sicheres Projekt-Löschen** (Kap. 08); reale Eigennutzung über
  1–2 Wochen, Reibung/Bugs fixen; kleines lokales Diagnose-Panel (JIT Kap. 14).
- **Abhängigkeiten:** Kap. 08 · M4, M5, M6.
- **DoD (testbar):**
  - Export erzeugt gültiges MD **und** JSON (Schema-Check; JSON re-importierbar → identisch).
  - Löschen entfernt DB-Rows **und** Projekt-Ordner; anschließend keine Restreferenzen.
  - **Akzeptanz (Produkt-DoD):** Du nutzt EchoNote selbst regelmäßig für echte Vorlesungen
    und ziehst es dem bisherigen Vorgehen vor.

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
