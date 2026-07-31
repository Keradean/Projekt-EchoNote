/// EchoNote — Persistenz (M1): Plain-SQLite via Drift + FTS5-Volltextindex.
///
/// v1 bewusst **ohne** SQLCipher (Verschlüsselung = v1.1) und **ohne** sqlite-vec
/// (Vektorsuche = v2). Vgl. `docs/architecture/05-datenmodell.md`.
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:echonote_domain/echonote_domain.dart' as dom;

part 'echonote_database.g.dart';

// ===========================================================================
// Tabellen (vgl. Kap. 05)
// ===========================================================================

class Projects extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get storagePath => text()();
  TextColumn get defaultLanguage => text().withDefault(const Constant('de'))();
  @override
  Set<Column> get primaryKey => {id};
}

class Recordings extends Table {
  TextColumn get id => text()();
  // `references()` allein erzeugt in Drift KEINE DDL-Constraint (es dient der
  // typsicheren Join-API). Für einen echten Fremdschlüssel inkl. CASCADE muss
  // die Klausel explizit gesetzt werden — `customConstraint` ersetzt dabei alle
  // Constraints der Spalte, `NOT NULL` gehört deshalb mit hinein.
  TextColumn get projectId => text().references(Projects, #id).customConstraint(
      'NOT NULL REFERENCES projects(id) ON DELETE CASCADE')();
  TextColumn get title => text()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('idle'))();
  IntColumn get sampleRate => integer().withDefault(const Constant(16000))();
  IntColumn get channels => integer().withDefault(const Constant(1))();
  @override
  Set<Column> get primaryKey => {id};
}

class Segments extends Table {
  TextColumn get id => text()();
  TextColumn get recordingId => text()
      .references(Recordings, #id)
      .customConstraint('NOT NULL REFERENCES recordings(id) ON DELETE CASCADE')();
  IntColumn get index => integer()();
  TextColumn get filePath => text()();
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();
  IntColumn get byteSize => integer().withDefault(const Constant(0))();
  TextColumn get sha256 => text().nullable()();
  BoolColumn get finalized => boolean().withDefault(const Constant(false))();
  TextColumn get transcriptionStatus =>
      text().withDefault(const Constant('pending'))();
  IntColumn get transcriptionAttempts =>
      integer().withDefault(const Constant(0))();
  @override
  Set<Column> get primaryKey => {id};
}

class Sentences extends Table {
  TextColumn get id => text()();
  TextColumn get recordingId => text()
      .references(Recordings, #id)
      .customConstraint('NOT NULL REFERENCES recordings(id) ON DELETE CASCADE')();
  TextColumn get segmentId => text()
      .references(Segments, #id)
      .customConstraint('NOT NULL REFERENCES segments(id) ON DELETE CASCADE')();
  TextColumn get content => text()(); // 'text' kollidiert mit Drifts text()-Builder
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();
  RealColumn get confidence => real()();
  TextColumn get audioSegmentId => text()();
  IntColumn get audioOffsetMs => integer()();
  BoolColumn get isUncertain => boolean().withDefault(const Constant(false))();
  TextColumn get model => text().withDefault(const Constant(''))();
  BoolColumn get editedByUser => boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {id};
}

class Summaries extends Table {
  TextColumn get id => text()();
  TextColumn get recordingId => text()
      .references(Recordings, #id)
      .customConstraint('NOT NULL REFERENCES recordings(id) ON DELETE CASCADE')();
  TextColumn get content => text()(); // 'text' kollidiert mit Drifts text()-Builder
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get level => text().withDefault(const Constant('standard'))();
  TextColumn get model => text().withDefault(const Constant(''))();
  TextColumn get basedOnTranscriptHash =>
      text().withDefault(const Constant(''))();
  @override
  Set<Column> get primaryKey => {id};
}

/// Eine angenommene Aussage einer Zusammenfassung (M7, Schema v5).
///
/// Bewusst **relational** statt als JSON-Blob in `summaries.content`: Die
/// Belegkette Aussage→Satz ist der Kern der Nachprüfbarkeit. Als Blob läge sie
/// außerhalb jeder Fremdschlüsselprüfung — ein gelöschter Satz hinterließe eine
/// Aussage, die auf ein Phantom zeigt. Genau diese Klasse von Waisen wurde in
/// M5.5 beseitigt; sie über die Zusammenfassung wieder einzuführen, wäre ein
/// Rückschritt.
class SummaryClaims extends Table {
  TextColumn get id => text()();
  TextColumn get summaryId => text()
      .references(Summaries, #id)
      .customConstraint('NOT NULL REFERENCES summaries(id) ON DELETE CASCADE')();
  IntColumn get position => integer()();
  TextColumn get content => text()();
  BoolColumn get isUncertain => boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {id};
}

/// Die Belege einer Aussage: Verweis auf **echte** Transkriptsätze.
class SummaryClaimSources extends Table {
  TextColumn get claimId => text().references(SummaryClaims, #id).customConstraint(
      'NOT NULL REFERENCES summary_claims(id) ON DELETE CASCADE')();
  TextColumn get sentenceId => text()
      .references(Sentences, #id)
      .customConstraint('NOT NULL REFERENCES sentences(id) ON DELETE CASCADE')();
  IntColumn get position => integer()();
  @override
  Set<Column> get primaryKey => {claimId, sentenceId};
}

/// Verworfene Aussagen — bleiben einsehbar, damit Verwerfen nicht heimlich ist.
class SummaryRejections extends Table {
  TextColumn get id => text()();
  TextColumn get summaryId => text()
      .references(Summaries, #id)
      .customConstraint('NOT NULL REFERENCES summaries(id) ON DELETE CASCADE')();
  IntColumn get position => integer()();
  TextColumn get content => text()();
  TextColumn get reason => text()();
  TextColumn get offendingToken => text().nullable()();
  @override
  Set<Column> get primaryKey => {id};
}

/// Fehlstellen: Abschnitte, die nicht verarbeitet werden konnten (M6b).
class SummaryGaps extends Table {
  TextColumn get id => text()();
  TextColumn get summaryId => text()
      .references(Summaries, #id)
      .customConstraint('NOT NULL REFERENCES summaries(id) ON DELETE CASCADE')();
  IntColumn get firstSentenceNumber => integer()();
  IntColumn get lastSentenceNumber => integer()();
  TextColumn get reason => text()();
  @override
  Set<Column> get primaryKey => {id};
}

// ===========================================================================
// Datenbank
// ===========================================================================

@DriftDatabase(tables: [
  Projects,
  Recordings,
  Segments,
  Sentences,
  Summaries,
  SummaryClaims,
  SummaryClaimSources,
  SummaryRejections,
  SummaryGaps,
])
class EchoNoteDatabase extends _$EchoNoteDatabase {
  EchoNoteDatabase(super.e);

  /// In-Memory-DB für Tests und DI-Smoke (M0). Datei-DB folgt in M2.
  factory EchoNoteDatabase.memory() => EchoNoteDatabase(NativeDatabase.memory());

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _createSearchIndexes(this);
          await _createIndexSyncTriggers(this);
          await _createGroundingTriggers(this);
        },
        onUpgrade: (m, from, to) async {
          // v2 (M3): persistierter Versuchszähler für Retry/dead_letter.
          if (from < 2) {
            await m.addColumn(segments, segments.transcriptionAttempts);
          }
          // v3 (M5): deutsche Tokenisierung (Entscheidung 9). Ein Tokenizer-
          // Wechsel lässt sich nicht „ändern" — die FTS-Tabellen müssen neu
          // gebaut UND aus den Sätzen neu befüllt werden, sonst durchsucht man
          // weiter den alten Index.
          if (from < 3) {
            await customStatement('DROP TABLE IF EXISTS sentences_fts');
            await _createSearchIndexes(this);
            await _rebuildSearchIndexes(this);
          }
          // v4 (M5.5): Referenz-Integrität. Die Tabellen trugen bisher keine
          // Fremdschlüssel — ein gelöschtes Projekt ließ Aufnahmen, Segmente,
          // Sätze UND beide Suchindizes zurück; der Inhalt blieb auffindbar.
          if (from < 4) {
            await _upgradeToReferentialIntegrity(this);
          }
          // v5 (M7): Die Zusammenfassung wird mit ihren Belegen gespeichert,
          // damit der Export sie mitschreiben kann. Bis v4 lag nur Fließtext in
          // `summaries.content` — daraus ließe sich keine Belegkette
          // rekonstruieren.
          if (from < 5) {
            await upgradeToGroundedSummaries(m, this);
          }
        },
        beforeOpen: (details) async {
          // SQLite prüft Fremdschlüssel nur, wenn es pro Verbindung eingeschaltet
          // wird — ohne das bleiben die Klauseln im Schema wirkungslos.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

/// Verlängert `ON DELETE CASCADE` bis in die **virtuellen** FTS-Tabellen.
///
/// Fremdschlüssel greifen dort nicht: `sentences_fts`/`sentences_trigram` sind
/// FTS5-Virtualtabellen und können gar nicht Ziel einer Constraint sein. Ohne
/// diese Trigger räumte ein Cascade zwar die Sätze ab, ließe aber die Indexzeilen
/// stehen — gelöschte Inhalte blieben also weiter auffindbar. Der Trigger sitzt
/// bewusst in der Datenbank statt im Repository: Er gilt für **jeden** Löschpfad,
/// auch für Cascades, die kein Dart-Code je anfasst.
Future<void> _createIndexSyncTriggers(EchoNoteDatabase db) async {
  await db.customStatement('''
    CREATE TRIGGER IF NOT EXISTS sentences_ad_fts AFTER DELETE ON sentences
    BEGIN
      DELETE FROM sentences_fts WHERE sentence_id = OLD.id;
      DELETE FROM sentences_trigram WHERE sentence_id = OLD.id;
    END
  ''');
}

/// Migrationsschritt v4→v5 (M7): Belegtabellen für die Zusammenfassung.
///
/// **Public**, damit der Migrationstest die echte Implementierung ausführt und
/// keine Kopie der Schrittfolge — dieselbe Haltung wie bei `purgeOrphans` (M5.5).
///
/// Der Altbestand (`summaries.content`, reiner Fließtext) bleibt unangetastet:
/// Aus ihm ließen sich Belege nicht rekonstruieren, und Erfinden wäre hier die
/// schlechteste aller Optionen. Eine alte Zusammenfassung erscheint danach ohne
/// Aussagen — sichtbar leer statt scheinbar belegt.
Future<void> upgradeToGroundedSummaries(Migrator m, EchoNoteDatabase db) async {
  await m.createTable(db.summaryClaims);
  await m.createTable(db.summaryClaimSources);
  await m.createTable(db.summaryRejections);
  await m.createTable(db.summaryGaps);
  await _createGroundingTriggers(db);
}

/// Hält die Zusage „**jede** gespeicherte Aussage ist belegt" auch beim Löschen.
///
/// `ON DELETE CASCADE` allein räumt nur die Beleg**zeile** ab: Verschwindet ein
/// zitierter Satz, bliebe die Aussage stehen — mit weniger oder gar keinen
/// Quellen. Sie sähe unverändert belegt aus, wäre aber nie in dieser Form durch
/// das Tor gekommen. Deshalb fällt die **Aussage selbst**, sobald einer ihrer
/// Belege verschwindet: Geprüft wurde gegen genau diese Satzmenge, nicht gegen
/// einen Rest davon.
///
/// Der Trigger sitzt wie der FTS-Trigger aus M5.5 in der Datenbank, damit er für
/// **jeden** Löschpfad gilt — auch für Cascades, die kein Dart-Code anfasst.
Future<void> _createGroundingTriggers(EchoNoteDatabase db) async {
  await db.customStatement('''
    CREATE TRIGGER IF NOT EXISTS summary_claims_ad_source
    AFTER DELETE ON summary_claim_sources
    BEGIN
      DELETE FROM summary_claims WHERE id = OLD.claim_id;
    END
  ''');
}

/// Legt beide Suchindizes an (Entscheidung 9).
///
/// - `sentences_fts` — Wortsuche: liefert Rang und Snippets.
///   `remove_diacritics 2` faltet Umlaute (`Prazision` findet „Präzision").
/// - `sentences_trigram` — Substringsuche: findet Wortteile in Komposita
///   (`Quantum` findet „Zeitquantum"), was die Wortsuche prinzipbedingt nicht kann.
Future<void> _createSearchIndexes(EchoNoteDatabase db) async {
  await db.customStatement(
    'CREATE VIRTUAL TABLE IF NOT EXISTS sentences_fts USING fts5('
    "sentence_id UNINDEXED, text, tokenize = 'unicode61 remove_diacritics 2')",
  );
  await db.customStatement(
    'CREATE VIRTUAL TABLE IF NOT EXISTS sentences_trigram USING fts5('
    "sentence_id UNINDEXED, text, tokenize = 'trigram remove_diacritics 1')",
  );
}

/// Rüstet Fremdschlüssel nach (Schema v4, M5.5).
///
/// Zwei Schritte, die beide nötig sind:
/// 1. **Bestehende Waisen entfernen.** Der Rebuild verhindert nur *künftige*
///    Waisen. Was durch frühere Löschungen schon verwaist ist, bliebe sonst
///    sauber ins neue Schema migriert — samt der Indexzeilen, über die es
///    weiterhin auffindbar wäre.
/// 2. **Tabellen mit Constraints neu erzeugen.** SQLite kennt kein
///    `ALTER TABLE … ADD CONSTRAINT`; der einzige Weg ist Kopieren-und-Ersetzen.
Future<void> _upgradeToReferentialIntegrity(EchoNoteDatabase db) async {
  await purgeOrphans(db);

  // --- 2) Tabellen mit Fremdschlüsseln neu aufbauen ---
  // Kinder zuerst, damit beim Umbenennen keine Referenz ins Leere zeigt.
  await _rebuildWithConstraints(
    db,
    table: 'sentences',
    columns: 'id, recording_id, segment_id, content, start_ms, end_ms, '
        'confidence, audio_segment_id, audio_offset_ms, is_uncertain, model, '
        'edited_by_user',
    ddl: '''
      "id" TEXT NOT NULL,
      "recording_id" TEXT NOT NULL REFERENCES recordings(id) ON DELETE CASCADE,
      "segment_id" TEXT NOT NULL REFERENCES segments(id) ON DELETE CASCADE,
      "content" TEXT NOT NULL,
      "start_ms" INTEGER NOT NULL,
      "end_ms" INTEGER NOT NULL,
      "confidence" REAL NOT NULL,
      "audio_segment_id" TEXT NOT NULL,
      "audio_offset_ms" INTEGER NOT NULL,
      "is_uncertain" INTEGER NOT NULL DEFAULT 0 CHECK ("is_uncertain" IN (0, 1)),
      "model" TEXT NOT NULL DEFAULT '',
      "edited_by_user" INTEGER NOT NULL DEFAULT 0 CHECK ("edited_by_user" IN (0, 1)),
      PRIMARY KEY ("id")''',
  );
  await _rebuildWithConstraints(
    db,
    table: 'summaries',
    columns: 'id, recording_id, content, created_at, level, model, '
        'based_on_transcript_hash',
    ddl: '''
      "id" TEXT NOT NULL,
      "recording_id" TEXT NOT NULL REFERENCES recordings(id) ON DELETE CASCADE,
      "content" TEXT NOT NULL,
      "created_at" INTEGER NOT NULL,
      "level" TEXT NOT NULL DEFAULT 'standard',
      "model" TEXT NOT NULL DEFAULT '',
      "based_on_transcript_hash" TEXT NOT NULL DEFAULT '',
      PRIMARY KEY ("id")''',
  );
  await _rebuildWithConstraints(
    db,
    table: 'segments',
    columns: 'id, recording_id, "index", file_path, start_ms, end_ms, '
        'byte_size, sha256, finalized, transcription_status, '
        'transcription_attempts',
    ddl: '''
      "id" TEXT NOT NULL,
      "recording_id" TEXT NOT NULL REFERENCES recordings(id) ON DELETE CASCADE,
      "index" INTEGER NOT NULL,
      "file_path" TEXT NOT NULL,
      "start_ms" INTEGER NOT NULL,
      "end_ms" INTEGER NOT NULL,
      "byte_size" INTEGER NOT NULL DEFAULT 0,
      "sha256" TEXT NULL,
      "finalized" INTEGER NOT NULL DEFAULT 0 CHECK ("finalized" IN (0, 1)),
      "transcription_status" TEXT NOT NULL DEFAULT 'pending',
      "transcription_attempts" INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY ("id")''',
  );
  await _rebuildWithConstraints(
    db,
    table: 'recordings',
    columns: 'id, project_id, title, started_at, ended_at, duration_ms, '
        'status, sample_rate, channels',
    ddl: '''
      "id" TEXT NOT NULL,
      "project_id" TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
      "title" TEXT NOT NULL,
      "started_at" INTEGER NOT NULL,
      "ended_at" INTEGER NULL,
      "duration_ms" INTEGER NOT NULL DEFAULT 0,
      "status" TEXT NOT NULL DEFAULT 'idle',
      "sample_rate" INTEGER NOT NULL DEFAULT 16000,
      "channels" INTEGER NOT NULL DEFAULT 1,
      PRIMARY KEY ("id")''',
  );

  await _createIndexSyncTriggers(db);
}

/// Entfernt verwaiste Datensätze aus Kerntabellen **und** beiden Suchindizes.
///
/// **Reihenfolge ist entscheidend: von der Wurzel abwärts.** Verwaisung pflanzt
/// sich nach unten fort — löscht man erst die Sätze, gelten sie noch als gültig,
/// weil ihre Aufnahme in diesem Moment existiert; erst deren späteres Entfernen
/// macht sie zu Waisen, und dann ist die Prüfung längst vorbei. Genau dieser
/// Fehler blieb im Unit-Test unsichtbar (dort räumte CASCADE nach) und trat erst
/// bei der echten Migration alter Tabellen ohne Constraints zutage.
///
/// Öffentlich, damit Tests **diese** Implementierung prüfen statt einer Kopie,
/// die stillschweigend auseinanderlaufen könnte.
Future<void> purgeOrphans(EchoNoteDatabase db) async {
  await db.customStatement(
    'DELETE FROM recordings WHERE project_id NOT IN (SELECT id FROM projects)',
  );
  await db.customStatement(
    'DELETE FROM segments WHERE recording_id NOT IN (SELECT id FROM recordings)',
  );
  await db.customStatement(
    'DELETE FROM summaries WHERE recording_id NOT IN (SELECT id FROM recordings)',
  );
  await db.customStatement(
    'DELETE FROM sentences WHERE recording_id NOT IN (SELECT id FROM recordings) '
    'OR segment_id NOT IN (SELECT id FROM segments)',
  );
  // Indexzeilen ohne zugehörigen Satz: der Grund, warum gelöschte Inhalte
  // bisher weiter in der Suche auftauchten.
  for (final table in const ['sentences_fts', 'sentences_trigram']) {
    await db.customStatement(
      'DELETE FROM $table WHERE sentence_id NOT IN (SELECT id FROM sentences)',
    );
  }
}

/// Kopiert eine Tabelle in eine Fassung mit Constraints (SQLite-Standardweg).
Future<void> _rebuildWithConstraints(
  EchoNoteDatabase db, {
  required String table,
  required String columns,
  required String ddl,
}) async {
  await db.customStatement('CREATE TABLE "${table}_new" ($ddl)');
  await db.customStatement(
    'INSERT INTO "${table}_new" ($columns) SELECT $columns FROM "$table"',
  );
  await db.customStatement('DROP TABLE "$table"');
  await db.customStatement('ALTER TABLE "${table}_new" RENAME TO "$table"');
}

/// Befüllt beide Indizes aus der Wahrheitsquelle `sentences` neu.
Future<void> _rebuildSearchIndexes(EchoNoteDatabase db) async {
  await db.customStatement('DELETE FROM sentences_fts');
  await db.customStatement('DELETE FROM sentences_trigram');
  await db.customStatement(
    'INSERT INTO sentences_fts(sentence_id, text) '
    'SELECT id, content FROM sentences',
  );
  await db.customStatement(
    'INSERT INTO sentences_trigram(sentence_id, text) '
    'SELECT id, content FROM sentences',
  );
}

// ===========================================================================
// Enum-Mapping (Speicherung als Name-String)
// ===========================================================================

String _recStatus(dom.RecordingStatus s) => s.name;
dom.RecordingStatus _recStatusFrom(String v) =>
    dom.RecordingStatus.values.firstWhere((e) => e.name == v,
        orElse: () => dom.RecordingStatus.idle);

String _txStatus(dom.TranscriptionStatus s) => s.name;
dom.TranscriptionStatus _txStatusFrom(String v) =>
    dom.TranscriptionStatus.values.firstWhere((e) => e.name == v,
        orElse: () => dom.TranscriptionStatus.pending);

// ===========================================================================
// Repository-Implementierungen (erfüllen die Domain-Verträge)
// ===========================================================================

dom.Err<T> _dbErr<T>(Object e) => dom.Err<T>(
      dom.AppError(
        code: dom.ErrorCodes.ioError,
        userMessage: 'Datenbankfehler.',
        details: e,
      ),
    );

class DriftProjectRepository implements dom.ProjectRepository {
  DriftProjectRepository(this._db);
  final EchoNoteDatabase _db;

  @override
  Future<dom.Result<void>> create(dom.Project p) async {
    try {
      await _db.into(_db.projects).insert(ProjectsCompanion.insert(
            id: p.id.value,
            name: p.name,
            createdAt: p.createdAt,
            storagePath: p.storagePath,
            defaultLanguage: Value(p.defaultLanguage),
          ));
      return const dom.Ok(null);
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<dom.Project?>> byId(dom.ProjectId id) async {
    try {
      final row = await (_db.select(_db.projects)
            ..where((t) => t.id.equals(id.value)))
          .getSingleOrNull();
      return dom.Ok(row == null ? null : _toProject(row));
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<List<dom.Project>>> all() async {
    try {
      final rows = await _db.select(_db.projects).get();
      return dom.Ok(rows.map(_toProject).toList());
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<void>> delete(dom.ProjectId id) async {
    try {
      await (_db.delete(_db.projects)..where((t) => t.id.equals(id.value))).go();
      return const dom.Ok(null);
    } catch (e) {
      return _dbErr(e);
    }
  }

  dom.Project _toProject(Project r) => dom.Project(
        id: dom.ProjectId(r.id),
        name: r.name,
        createdAt: r.createdAt,
        storagePath: r.storagePath,
        defaultLanguage: r.defaultLanguage,
      );
}

class DriftRecordingRepository implements dom.RecordingRepository {
  DriftRecordingRepository(this._db);
  final EchoNoteDatabase _db;

  @override
  Future<dom.Result<void>> upsert(dom.Recording r) async {
    try {
      await _db.into(_db.recordings).insertOnConflictUpdate(
            RecordingsCompanion.insert(
              id: r.id.value,
              projectId: r.projectId.value,
              title: r.title,
              startedAt: r.startedAt,
              endedAt: Value(r.endedAt),
              durationMs: Value(r.durationMs),
              status: Value(_recStatus(r.status)),
              sampleRate: Value(r.sampleRate),
              channels: Value(r.channels),
            ),
          );
      return const dom.Ok(null);
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<dom.Recording?>> byId(dom.RecordingId id) async {
    try {
      final row = await (_db.select(_db.recordings)
            ..where((t) => t.id.equals(id.value)))
          .getSingleOrNull();
      return dom.Ok(row == null ? null : _toRec(row));
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<List<dom.Recording>>> byProject(dom.ProjectId p) async {
    try {
      final rows = await (_db.select(_db.recordings)
            ..where((t) => t.projectId.equals(p.value)))
          .get();
      return dom.Ok(rows.map(_toRec).toList());
    } catch (e) {
      return _dbErr(e);
    }
  }

  /// Ein nacktes `DELETE` — mit Absicht.
  ///
  /// Alles Weitere leistet die Datenbank: `ON DELETE CASCADE` räumt Segmente,
  /// Sätze, Zusammenfassung und Belegkette ab, die Trigger aus M5.5 verlängern
  /// den Cascade bis in `sentences_fts` und `sentences_trigram`. Ein
  /// nachgebauter Löschpfad in Dart wäre die Stelle, an der eines Tages ein
  /// neuer Index vergessen würde.
  ///
  /// Wirkt nur bei `PRAGMA foreign_keys = ON` (steht in `beforeOpen`).
  @override
  Future<dom.Result<void>> delete(dom.RecordingId id) async {
    try {
      await (_db.delete(_db.recordings)..where((t) => t.id.equals(id.value)))
          .go();
      return const dom.Ok(null);
    } catch (e) {
      return _dbErr(e);
    }
  }

  dom.Recording _toRec(Recording r) => dom.Recording(
        id: dom.RecordingId(r.id),
        projectId: dom.ProjectId(r.projectId),
        title: r.title,
        startedAt: r.startedAt,
        endedAt: r.endedAt,
        durationMs: r.durationMs,
        status: _recStatusFrom(r.status),
        sampleRate: r.sampleRate,
        channels: r.channels,
      );
}

class DriftSegmentRepository implements dom.SegmentRepository {
  DriftSegmentRepository(this._db);
  final EchoNoteDatabase _db;

  @override
  Future<dom.Result<void>> upsert(dom.Segment s) async {
    try {
      await _db.into(_db.segments).insertOnConflictUpdate(
            SegmentsCompanion.insert(
              id: s.id.value,
              recordingId: s.recordingId.value,
              index: s.index,
              filePath: s.filePath,
              startMs: s.startMs,
              endMs: s.endMs,
              byteSize: Value(s.byteSize),
              sha256: Value(s.sha256),
              finalized: Value(s.finalized),
              transcriptionStatus: Value(_txStatus(s.transcriptionStatus)),
              transcriptionAttempts: Value(s.transcriptionAttempts),
            ),
          );
      return const dom.Ok(null);
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<List<dom.Segment>>> orphanedInProgress() async {
    try {
      final rows = await (_db.select(_db.segments)
            ..where((t) => t.transcriptionStatus.equals('inProgress')))
          .get();
      return dom.Ok(rows.map(_toSeg).toList());
    } catch (e) {
      return _dbErr(e);
    }
  }

  /// v1 läuft als **einzelne** Desktop-Instanz. Ein beim Start vorgefundenes
  /// `inProgress` kann daher nur von einem Prozess stammen, den es nicht mehr
  /// gibt — es wird zurückgeholt statt hängen zu bleiben.
  @override
  Future<dom.Result<int>> reclaimOrphaned() async {
    try {
      final n = await (_db.update(_db.segments)
            ..where((t) => t.transcriptionStatus.equals('inProgress')))
          .write(const SegmentsCompanion(
        transcriptionStatus: Value('pending'),
      ));
      return dom.Ok(n);
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<List<dom.Segment>>> byRecording(dom.RecordingId r) async {
    try {
      final rows = await (_db.select(_db.segments)
            ..where((t) => t.recordingId.equals(r.value))
            ..orderBy([(t) => OrderingTerm(expression: t.index)]))
          .get();
      return dom.Ok(rows.map(_toSeg).toList());
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<List<dom.Segment>>> pending() async {
    try {
      final rows = await (_db.select(_db.segments)
            ..where((t) => t.transcriptionStatus.equals('pending')))
          .get();
      return dom.Ok(rows.map(_toSeg).toList());
    } catch (e) {
      return _dbErr(e);
    }
  }

  dom.Segment _toSeg(Segment r) => dom.Segment(
        id: dom.SegmentId(r.id),
        recordingId: dom.RecordingId(r.recordingId),
        index: r.index,
        filePath: r.filePath,
        startMs: r.startMs,
        endMs: r.endMs,
        byteSize: r.byteSize,
        sha256: r.sha256,
        finalized: r.finalized,
        transcriptionStatus: _txStatusFrom(r.transcriptionStatus),
        transcriptionAttempts: r.transcriptionAttempts,
      );
}

class DriftTranscriptRepository implements dom.TranscriptRepository {
  DriftTranscriptRepository(this._db);
  final EchoNoteDatabase _db;

  @override
  Future<dom.Result<void>> upsertSentences(
      List<dom.TranscriptSentence> sentences) async {
    try {
      await _db.transaction(() => _writeSentences(sentences));
      return const dom.Ok(null);
    } catch (e) {
      return _dbErr(e);
    }
  }

  /// Schreibt Sätze inkl. FTS-Spiegel. Erwartet einen offenen Transaktionskontext.
  Future<void> _writeSentences(List<dom.TranscriptSentence> sentences) async {
    for (final s in sentences) {
      await _db.into(_db.sentences).insertOnConflictUpdate(
            SentencesCompanion.insert(
              id: s.id.value,
              recordingId: s.recordingId.value,
              segmentId: s.segmentId.value,
              content: s.text,
              startMs: s.startMs,
              endMs: s.endMs,
              confidence: s.confidence,
              audioSegmentId: s.audioRef.segmentId.value,
              audioOffsetMs: s.audioRef.offsetMs,
              isUncertain: Value(s.isUncertain),
              model: Value(s.model),
              editedByUser: Value(s.editedByUser),
            ),
          );
      await _mirrorToIndexes(s.id.value, s.text);
    }
  }

  /// Spiegelt einen Satz in **beide** Suchindizes.
  ///
  /// Bewusst der einzige Schreibpfad für die Indizes: Würden Wort- und
  /// Substringindex an getrennten Stellen gepflegt, könnte ein Absturz den einen
  /// aktuell und den anderen veraltet zurücklassen — die Suche fände dann je nach
  /// Anfrage unterschiedliche Wahrheiten. Beide Aufrufe laufen daher immer im
  /// selben Transaktionskontext wie der Satz selbst.
  Future<void> _mirrorToIndexes(String sentenceId, String text) async {
    for (final table in const ['sentences_fts', 'sentences_trigram']) {
      await customStatementUpdate(
        _db,
        'DELETE FROM $table WHERE sentence_id = ?',
        [sentenceId],
      );
      await customStatementUpdate(
        _db,
        'INSERT INTO $table(sentence_id, text) VALUES (?, ?)',
        [sentenceId, text],
      );
    }
  }

  /// Entfernt einen Satz aus **beiden** Indizes (gleicher Pfad, gleiche Regel).
  Future<void> _removeFromIndexes(String sentenceId) async {
    for (final table in const ['sentences_fts', 'sentences_trigram']) {
      await customStatementUpdate(
        _db,
        'DELETE FROM $table WHERE sentence_id = ?',
        [sentenceId],
      );
    }
  }

  @override
  Future<dom.Result<void>> replaceSegmentSentences(
    dom.SegmentId segment,
    List<dom.TranscriptSentence> sentences,
  ) async {
    try {
      await _db.transaction(() async {
        // Alte Sätze dieses Segments samt beider Index-Spiegel entfernen …
        final old = await (_db.select(_db.sentences)
              ..where((t) => t.segmentId.equals(segment.value)))
            .get();
        for (final row in old) {
          await _removeFromIndexes(row.id);
        }
        await (_db.delete(_db.sentences)
              ..where((t) => t.segmentId.equals(segment.value)))
            .go();
        // … dann die neuen schreiben.
        await _writeSentences(sentences);
      });
      return const dom.Ok(null);
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<List<dom.TranscriptSentence>>> bySegment(
      dom.SegmentId s) async {
    try {
      final rows = await (_db.select(_db.sentences)
            ..where((t) => t.segmentId.equals(s.value))
            ..orderBy([(t) => OrderingTerm(expression: t.startMs)]))
          .get();
      return dom.Ok(rows.map(_toSentence).toList());
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<List<dom.TranscriptSentence>>> byRecording(
      dom.RecordingId r) async {
    try {
      final rows = await (_db.select(_db.sentences)
            ..where((t) => t.recordingId.equals(r.value))
            ..orderBy([(t) => OrderingTerm(expression: t.startMs)]))
          .get();
      return dom.Ok(rows.map(_toSentence).toList());
    } catch (e) {
      return _dbErr(e);
    }
  }

  /// Deutsche Volltextsuche (Entscheidung 9).
  ///
  /// Zwei Durchgänge, bewusst in dieser Reihenfolge:
  /// 1. **Wortsuche** (`unicode61`) — präzise, mit bm25-Rang und Snippet.
  /// 2. **Substringsuche** (`trigram`) — findet Wortteile in Komposita
  ///    (`Quantum` in „Zeitquantum"), die Schritt 1 prinzipbedingt verfehlt.
  ///
  /// Worttreffer stehen **immer** über Substringtreffern: Wer „Quantum" sucht und
  /// das Wort exakt gesagt wurde, darf nicht hinter „Zeitquantum" landen.
  @override
  Future<dom.Result<List<dom.SearchHit>>> search(String query) async {
    final term = query.trim();
    if (term.isEmpty) return const dom.Ok([]);

    try {
      final wordHits = await _queryIndex(
        table: 'sentences_fts',
        query: _asPhrase(term),
        exact: true,
      );

      // Trigram braucht mindestens 3 Zeichen; darunter liefert es nichts und
      // die Wortsuche ist ohnehin die richtige Antwort (z. B. „KI", „DB").
      final substringHits = term.length < 3
          ? const <dom.SearchHit>[]
          : await _queryIndex(
              table: 'sentences_trigram',
              query: _asPhrase(term),
              exact: false,
            );

      final seen = <String>{for (final h in wordHits) h.sentenceId.value};
      return dom.Ok([
        ...wordHits,
        ...substringHits.where((h) => seen.add(h.sentenceId.value)),
      ]);
    } catch (e) {
      return _dbErr(e);
    }
  }

  /// Nutzereingabe als FTS5-Phrase quoten.
  ///
  /// Ohne Quoting würden Zeichen wie `-`, `*` oder `"` als FTS5-Syntax gelesen —
  /// eine Suche nach `Ein-/Ausgabe` wäre dann ein Syntaxfehler statt einer Suche.
  String _asPhrase(String term) => '"${term.replaceAll('"', '""')}"';

  Future<List<dom.SearchHit>> _queryIndex({
    required String table,
    required String query,
    required bool exact,
  }) async {
    final rows = await _db.customSelect(
      'SELECT f.sentence_id AS sid, '
      "snippet($table, 1, '[', ']', '…', 12) AS snip, "
      'bm25($table) AS score, '
      's.recording_id AS rid, s.audio_segment_id AS aseg, '
      's.audio_offset_ms AS aoff '
      'FROM $table f '
      'JOIN sentences s ON s.id = f.sentence_id '
      'WHERE $table MATCH ? ORDER BY score',
      variables: [Variable<String>(query)],
    ).get();

    return rows.map((row) {
      // bm25 ist kleiner = besser; negiert wird größer = besser. Substring-
      // Treffer bekommen zusätzlich einen Abschlag, damit die Rangfolge auch
      // dann stimmt, wenn ein Aufrufer beide Listen erneut sortiert.
      final score = -row.read<double>('score') - (exact ? 0 : 1000);
      return dom.SearchHit(
        sentenceId: dom.SentenceId(row.read<String>('sid')),
        recordingId: dom.RecordingId(row.read<String>('rid')),
        snippet: row.read<String>('snip'),
        audioRef: dom.AudioRef(
          segmentId: dom.SegmentId(row.read<String>('aseg')),
          offsetMs: row.read<int>('aoff'),
        ),
        score: score,
      );
    }).toList();
  }

  dom.TranscriptSentence _toSentence(Sentence r) => _sentenceToDomain(r);
}

dom.TranscriptSentence _sentenceToDomain(Sentence r) => dom.TranscriptSentence(
      id: dom.SentenceId(r.id),
      recordingId: dom.RecordingId(r.recordingId),
      segmentId: dom.SegmentId(r.segmentId),
      text: r.content,
      startMs: r.startMs,
      endMs: r.endMs,
      confidence: r.confidence,
      audioRef: dom.AudioRef(
        segmentId: dom.SegmentId(r.audioSegmentId),
        offsetMs: r.audioOffsetMs,
      ),
      isUncertain: r.isUncertain,
      model: r.model,
      editedByUser: r.editedByUser,
    );

class DriftSummaryRepository implements dom.SummaryRepository {
  DriftSummaryRepository(this._db);
  final EchoNoteDatabase _db;

  /// Schreibt Zusammenfassung **samt Belegen** in einer Transaktion.
  ///
  /// Eine Aufnahme trägt genau eine Zusammenfassung; ein neuer Lauf ersetzt den
  /// alten vollständig. Das Ersetzen läuft über `DELETE` statt über ein Update
  /// der Kopfzeile: Sonst blieben Aussagen des vorigen Laufs stehen und
  /// mischten sich unter die neuen — belegt zwar, aber aus einem anderen
  /// Ergebnis. Der Cascade räumt Aussagen, Belege, Verwerfungen und Fehlstellen
  /// gemeinsam ab.
  ///
  /// `summaries.content` trägt weiterhin die flache Textfassung — sie ist
  /// **abgeleitet** und wird beim Lesen nicht verwendet; maßgeblich sind die
  /// Aussagen mit ihren Belegen.
  @override
  Future<dom.Result<void>> upsert(dom.Summary s) async {
    try {
      await _db.transaction(() async {
        await (_db.delete(_db.summaries)
              ..where((t) => t.recordingId.equals(s.recordingId.value)))
            .go();

        await _db.into(_db.summaries).insert(SummariesCompanion.insert(
              id: s.id.value,
              recordingId: s.recordingId.value,
              content: s.plainText,
              createdAt: s.createdAt,
              level: Value(s.level),
              model: Value(s.model),
              basedOnTranscriptHash: Value(s.basedOnTranscriptHash),
            ));

        for (var i = 0; i < s.result.accepted.length; i++) {
          final claim = s.result.accepted[i];
          final claimId = '${s.id.value}_c$i';
          await _db.into(_db.summaryClaims).insert(SummaryClaimsCompanion.insert(
                id: claimId,
                summaryId: s.id.value,
                position: i,
                content: claim.text,
                isUncertain: Value(claim.isUncertain),
              ));
          for (var j = 0; j < claim.sources.length; j++) {
            await _db
                .into(_db.summaryClaimSources)
                .insert(SummaryClaimSourcesCompanion.insert(
                  claimId: claimId,
                  sentenceId: claim.sources[j].id.value,
                  position: j,
                ));
          }
        }

        for (var i = 0; i < s.result.rejected.length; i++) {
          final r = s.result.rejected[i];
          await _db
              .into(_db.summaryRejections)
              .insert(SummaryRejectionsCompanion.insert(
                id: '${s.id.value}_r$i',
                summaryId: s.id.value,
                position: i,
                content: r.text,
                reason: r.reason.name,
                offendingToken: Value(r.offendingToken),
              ));
        }

        for (var i = 0; i < s.gaps.length; i++) {
          final g = s.gaps[i];
          await _db.into(_db.summaryGaps).insert(SummaryGapsCompanion.insert(
                id: '${s.id.value}_g$i',
                summaryId: s.id.value,
                firstSentenceNumber: g.firstSentenceNumber,
                lastSentenceNumber: g.lastSentenceNumber,
                reason: g.reason,
              ));
        }
      });
      return const dom.Ok(null);
    } catch (e) {
      return _dbErr(e);
    }
  }

  @override
  Future<dom.Result<dom.Summary?>> byRecording(dom.RecordingId r) async {
    try {
      final row = await (_db.select(_db.summaries)
            ..where((t) => t.recordingId.equals(r.value)))
          .getSingleOrNull();
      if (row == null) return const dom.Ok(null);

      // Aussagen mit ihren Quellsätzen — der Join ist der Punkt der Übung:
      // Was hier zurückkommt, sind echte Sätze samt `audio_ref`, nicht bloß
      // gespeicherte Nummern.
      final claimRows = await (_db.select(_db.summaryClaims)
            ..where((t) => t.summaryId.equals(row.id))
            ..orderBy([(t) => OrderingTerm(expression: t.position)]))
          .get();

      final claims = <dom.GroundedClaim>[];
      for (final c in claimRows) {
        final joined = await (_db.select(_db.summaryClaimSources).join([
          innerJoin(
            _db.sentences,
            _db.sentences.id.equalsExp(_db.summaryClaimSources.sentenceId),
          ),
        ])
              ..where(_db.summaryClaimSources.claimId.equals(c.id))
              ..orderBy([
                OrderingTerm(expression: _db.summaryClaimSources.position),
              ]))
            .get();

        final sources =
            joined.map((r) => _sentenceToDomain(r.readTable(_db.sentences)));
        claims.add(dom.GroundedClaim(
          text: c.content,
          sources: sources.toList(),
          isUncertain: c.isUncertain,
        ));
      }

      final rejectedRows = await (_db.select(_db.summaryRejections)
            ..where((t) => t.summaryId.equals(row.id))
            ..orderBy([(t) => OrderingTerm(expression: t.position)]))
          .get();
      final gapRows = await (_db.select(_db.summaryGaps)
            ..where((t) => t.summaryId.equals(row.id))
            ..orderBy([(t) => OrderingTerm(expression: t.firstSentenceNumber)]))
          .get();

      return dom.Ok(dom.Summary(
        id: dom.SummaryId(row.id),
        recordingId: dom.RecordingId(row.recordingId),
        createdAt: row.createdAt,
        result: dom.GroundingResult(
          accepted: claims,
          rejected: [
            for (final r in rejectedRows)
              dom.RejectedClaim(
                text: r.content,
                reason: dom.RejectionReason.values
                    .firstWhere((v) => v.name == r.reason),
                offendingToken: r.offendingToken,
              ),
          ],
          // Eine abgelehnte Zusammenfassung wird gar nicht erst gespeichert —
          // gespeichert ist immer ein ausgeliefertes Ergebnis.
          summaryRejected: false,
        ),
        gaps: [
          for (final g in gapRows)
            dom.UnprocessedSection(
              firstSentenceNumber: g.firstSentenceNumber,
              lastSentenceNumber: g.lastSentenceNumber,
              reason: g.reason,
            ),
        ],
        level: row.level,
        model: row.model,
        basedOnTranscriptHash: row.basedOnTranscriptHash,
      ));
    } catch (e) {
      return _dbErr(e);
    }
  }
}

/// Kleiner Helfer für parametrisierte Raw-Statements (FTS-Pflege).
Future<void> customStatementUpdate(
  EchoNoteDatabase db,
  String sql,
  List<Object?> args,
) =>
    db.customStatement(sql, args);
