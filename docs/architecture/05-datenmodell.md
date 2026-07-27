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
- **Zwei FTS5-Indizes** über `TranscriptSentence.text` (Entscheidung 9, deutsche
  Tokenisierung — ab Schema v3):
  - `sentences_fts` mit `unicode61 remove_diacritics 2` — Wortsuche, BM25-Rang, Snippet.
  - `sentences_trigram` mit `trigram remove_diacritics 1` — Substringsuche, damit
    Wortteile in Komposita gefunden werden (`Quantum` → „Zeitquantum").
  Beide werden in **derselben Transaktion** wie der Satz gepflegt; Worttreffer stehen
  in den Ergebnissen über Substringtreffern. Grenzen (ß/ss, Stammformen) siehe B-9.
- **FTS5-Tabelle** über `TranscriptSentence.text` → BM25-Volltextsuche; Treffer trägt
  `audio_ref` → Sprung zur Audiostelle.
- B-Tree-Indizes auf Fremdschlüsseln, `Segment.transcription_status`, Zeitfeldern
  (`start_ms`) für schnelle Transkript-/Sprung-Navigation.

## Referenz-Integrität (ab Schema v4)
Die Besitzkette Projekt→Aufnahme→Segment→Satz/Summary trägt Fremdschlüssel mit
`ON DELETE CASCADE`. Zwei Fallstricke sind dabei ausdrücklich adressiert:
- **`references()` allein genügt in Drift nicht** — es erzeugt keine DDL-Constraint
  (es dient der typsicheren Join-API). Nötig ist `customConstraint`.
- **`CASCADE` erreicht die FTS-Tabellen nicht** — Virtualtabellen können kein
  Constraint-Ziel sein. Ein `AFTER DELETE`-Trigger auf `sentences` räumt deshalb
  beide Suchindizes mit ab. Ohne ihn blieben gelöschte Inhalte auffindbar.

Damit ist „Projekt sicher löschen" (Kap. 08, M7) auf DB-Ebene abgesichert und nicht
von der Disziplin einzelner Löschpfade abhängig.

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
