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
  TextColumn get projectId => text().references(Projects, #id)();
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
  TextColumn get recordingId => text().references(Recordings, #id)();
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
  TextColumn get recordingId => text().references(Recordings, #id)();
  TextColumn get segmentId => text().references(Segments, #id)();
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
  TextColumn get recordingId => text().references(Recordings, #id)();
  TextColumn get content => text()(); // 'text' kollidiert mit Drifts text()-Builder
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get level => text().withDefault(const Constant('standard'))();
  TextColumn get model => text().withDefault(const Constant(''))();
  TextColumn get basedOnTranscriptHash =>
      text().withDefault(const Constant(''))();
  @override
  Set<Column> get primaryKey => {id};
}

// ===========================================================================
// Datenbank
// ===========================================================================

@DriftDatabase(tables: [Projects, Recordings, Segments, Sentences, Summaries])
class EchoNoteDatabase extends _$EchoNoteDatabase {
  EchoNoteDatabase(super.e);

  /// In-Memory-DB für Tests und DI-Smoke (M0). Datei-DB folgt in M2.
  factory EchoNoteDatabase.memory() => EchoNoteDatabase(NativeDatabase.memory());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          // FTS5-Volltextindex über Satztexte (manuell gepflegt).
          await customStatement(
            "CREATE VIRTUAL TABLE sentences_fts USING fts5("
            "sentence_id UNINDEXED, text, tokenize = 'unicode61')",
          );
        },
        onUpgrade: (m, from, to) async {
          // v2 (M3): persistierter Versuchszähler für Retry/dead_letter.
          if (from < 2) {
            await m.addColumn(segments, segments.transcriptionAttempts);
          }
        },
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
      // FTS spiegeln: alten Eintrag entfernen, neuen einfügen.
      await customStatementUpdate(
        _db,
        'DELETE FROM sentences_fts WHERE sentence_id = ?',
        [s.id.value],
      );
      await customStatementUpdate(
        _db,
        'INSERT INTO sentences_fts(sentence_id, text) VALUES (?, ?)',
        [s.id.value, s.text],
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
        // Alte Sätze dieses Segments samt FTS-Spiegel entfernen …
        final old = await (_db.select(_db.sentences)
              ..where((t) => t.segmentId.equals(segment.value)))
            .get();
        for (final row in old) {
          await customStatementUpdate(
            _db,
            'DELETE FROM sentences_fts WHERE sentence_id = ?',
            [row.id],
          );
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

  @override
  Future<dom.Result<List<dom.SearchHit>>> search(String query) async {
    try {
      final rows = await _db.customSelect(
        'SELECT f.sentence_id AS sid, '
        "snippet(sentences_fts, 1, '[', ']', '…', 12) AS snip, "
        'bm25(sentences_fts) AS score, '
        's.recording_id AS rid, s.audio_segment_id AS aseg, '
        's.audio_offset_ms AS aoff '
        'FROM sentences_fts f '
        'JOIN sentences s ON s.id = f.sentence_id '
        'WHERE sentences_fts MATCH ? ORDER BY score',
        variables: [Variable<String>(query)],
      ).get();
      return dom.Ok(rows.map((row) {
        final sid = row.read<String>('sid');
        return dom.SearchHit(
          sentenceId: dom.SentenceId(sid),
          recordingId: dom.RecordingId(row.read<String>('rid')),
          snippet: row.read<String>('snip'),
          audioRef: dom.AudioRef(
            segmentId: dom.SegmentId(row.read<String>('aseg')),
            offsetMs: row.read<int>('aoff'),
          ),
          // bm25 ist kleiner = besser; als Score negieren (größer = besser).
          score: -row.read<double>('score'),
        );
      }).toList());
    } catch (e) {
      return _dbErr(e);
    }
  }

  dom.TranscriptSentence _toSentence(Sentence r) => dom.TranscriptSentence(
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
}

class DriftSummaryRepository implements dom.SummaryRepository {
  DriftSummaryRepository(this._db);
  final EchoNoteDatabase _db;

  @override
  Future<dom.Result<void>> upsert(dom.Summary s) async {
    try {
      await _db.into(_db.summaries).insertOnConflictUpdate(
            SummariesCompanion.insert(
              id: s.id.value,
              recordingId: s.recordingId.value,
              content: s.text,
              createdAt: s.createdAt,
              level: Value(s.level),
              model: Value(s.model),
              basedOnTranscriptHash: Value(s.basedOnTranscriptHash),
            ),
          );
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
      return dom.Ok(row == null
          ? null
          : dom.Summary(
              id: dom.SummaryId(row.id),
              recordingId: dom.RecordingId(row.recordingId),
              text: row.content,
              createdAt: row.createdAt,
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
