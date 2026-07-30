// Nur die öffentliche DB-API zeigen — vermeidet Namenskollision der
// Drift-Row-Klassen (Project/Recording/…) mit den Domain-Entitäten.
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:test/test.dart';

void main() {
  late EchoNoteDatabase db;
  setUp(() => db = EchoNoteDatabase.memory());
  tearDown(() => db.close());

  test('schemaVersion wächst monoton (v4 Referenz-Integrität, v5 Belegtabellen)',
      () {
    // Bewusst kein Literal: Die Zahl ist hier nicht das Testziel, sie wandert
    // bei jedem Migrationsschritt weiter.
    expect(db.schemaVersion, greaterThanOrEqualTo(5));
  });

  test('Migration v2→v3 baut die Suchindizes neu auf — nicht nur die Tabellen',
      () async {
    // v2-Zustand nachbilden: alter Wortindex, KEIN Trigram-Index.
    await db.customStatement('DROP TABLE sentences_fts');
    await db.customStatement('DROP TABLE IF EXISTS sentences_trigram');
    await db.customStatement(
      "CREATE VIRTUAL TABLE sentences_fts USING fts5("
      "sentence_id UNINDEXED, text, tokenize = 'unicode61')",
    );

    // Bestandsdaten aus v2 — bewusst mit Kompositum und Umlaut.
    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p-alt'),
      name: 'Alt',
      createdAt: DateTime(2026),
      storagePath: '/tmp',
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: const RecordingId('r-alt'),
      projectId: const ProjectId('p-alt'),
      title: 'Alt',
      startedAt: DateTime(2026),
    ));
    await DriftSegmentRepository(db).upsert(const Segment(
      id: SegmentId('s-alt'),
      recordingId: RecordingId('r-alt'),
      index: 1,
      filePath: 'part_0001.opus',
      startMs: 0,
      endMs: 300000,
    ));
    // Direkt in die Tabellen schreiben, wie es v2 getan hätte.
    await db.customStatement(
      "INSERT INTO sentences (id, recording_id, segment_id, content, start_ms, "
      "end_ms, confidence, audio_segment_id, audio_offset_ms) VALUES "
      "('alt1','r-alt','s-alt','Das Zeitquantum der Präzision.',0,1000,0.9,'s-alt',0)",
    );
    await db.customStatement(
      "INSERT INTO sentences_fts(sentence_id, text) "
      "VALUES ('alt1','Das Zeitquantum der Präzision.')",
    );

    final repo = DriftTranscriptRepository(db);
    // Vor der Migration: der alte Wortindex findet das Kompositum nicht.
    final beforeRows = await db
        .customSelect("SELECT count(*) AS c FROM sentences_fts "
            "WHERE sentences_fts MATCH '\"Quantum\"'")
        .getSingle();
    expect(beforeRows.read<int>('c'), 0,
        reason: 'v2-Tokenizer kann Wortteile in Komposita nicht finden');

    // --- Migrationsschritt v2→v3 ausführen ---
    await db.customStatement('DROP TABLE IF EXISTS sentences_fts');
    await db.customStatement(
      'CREATE VIRTUAL TABLE IF NOT EXISTS sentences_fts USING fts5('
      "sentence_id UNINDEXED, text, tokenize = 'unicode61 remove_diacritics 2')",
    );
    await db.customStatement(
      'CREATE VIRTUAL TABLE IF NOT EXISTS sentences_trigram USING fts5('
      "sentence_id UNINDEXED, text, tokenize = 'trigram remove_diacritics 1')",
    );
    await db.customStatement('DELETE FROM sentences_fts');
    await db.customStatement('DELETE FROM sentences_trigram');
    await db.customStatement(
      'INSERT INTO sentences_fts(sentence_id, text) SELECT id, content FROM sentences',
    );
    await db.customStatement(
      'INSERT INTO sentences_trigram(sentence_id, text) SELECT id, content FROM sentences',
    );

    // Danach: Bestandsdaten sind erhalten UND neu indiziert.
    final rows = await db
        .customSelect("SELECT content FROM sentences WHERE id = 'alt1'")
        .get();
    expect(rows.single.read<String>('content'), contains('Zeitquantum'));

    expect((await repo.search('Quantum')).valueOrNull, isNotEmpty,
        reason: 'ohne Neuaufbau bliebe der alte Index aktiv und die '
            'Kompositum-Suche stillschweigend wirkungslos');
    expect((await repo.search('Prazision')).valueOrNull, isNotEmpty);
  });

  test('Migration v1→v2 ergänzt transcriptionAttempts ohne Datenverlust',
      () async {
    // v1-Zustand nachbilden: Tabelle ohne die v2-Spalte, mit Bestandsdaten.
    await db.customStatement('DROP TABLE segments');
    await db.customStatement('''
      CREATE TABLE segments (
        id TEXT NOT NULL PRIMARY KEY,
        recording_id TEXT NOT NULL REFERENCES recordings (id),
        "index" INTEGER NOT NULL,
        file_path TEXT NOT NULL,
        start_ms INTEGER NOT NULL,
        end_ms INTEGER NOT NULL,
        byte_size INTEGER NOT NULL DEFAULT 0,
        sha256 TEXT NULL,
        finalized INTEGER NOT NULL DEFAULT 0 CHECK (finalized IN (0, 1)),
        transcription_status TEXT NOT NULL DEFAULT 'pending'
      )''');
    // Die referenzierte Aufnahme muss existieren — seit v3 sind Fremdschlüssel
    // eingeschaltet, und diese Tabelle trägt (anders als die generierten) eine
    // echte REFERENCES-Klausel.
    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p-alt'),
      name: 'Alt',
      createdAt: DateTime(2026),
      storagePath: '/tmp',
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: const RecordingId('r-alt'),
      projectId: const ProjectId('p-alt'),
      title: 'Alt',
      startedAt: DateTime(2026),
    ));
    await db.customStatement(
      "INSERT INTO segments (id, recording_id, \"index\", file_path, start_ms, "
      "end_ms, transcription_status) VALUES "
      "('alt', 'r-alt', 1, 'part_0001.opus', 0, 300000, 'transcribed')",
    );

    // Migrationsschritt ausführen …
    await db.customStatement(
      'ALTER TABLE segments ADD COLUMN transcription_attempts '
      'INTEGER NOT NULL DEFAULT 0',
    );

    // … Altdaten sind erhalten, neue Spalte hat den Default.
    final rows = await db.customSelect(
      'SELECT transcription_status AS st, transcription_attempts AS at '
      "FROM segments WHERE id = 'alt'",
    ).get();
    expect(rows, hasLength(1));
    expect(rows.single.read<String>('st'), 'transcribed');
    expect(rows.single.read<int>('at'), 0);
  });

  test('Round-Trip Project→Recording→Segment→Sentences + FTS-Suche + Löschen',
      () async {
    final projects = DriftProjectRepository(db);
    final recs = DriftRecordingRepository(db);
    final segs = DriftSegmentRepository(db);
    final tx = DriftTranscriptRepository(db);

    const pid = ProjectId('p1');
    const rid = RecordingId('r1');
    const sid = SegmentId('s1');

    expect(
      (await projects.create(Project(
        id: pid,
        name: 'Vorlesung',
        createdAt: DateTime(2026, 1, 1),
        storagePath: '/tmp/p1',
      )))
          .isOk,
      isTrue,
    );
    expect(
      (await recs.upsert(Recording(
        id: rid,
        projectId: pid,
        title: 'Vorlesung 3',
        startedAt: DateTime(2026, 1, 1),
      )))
          .isOk,
      isTrue,
    );
    expect(
      (await segs.upsert(Segment(
        id: sid,
        recordingId: rid,
        index: 0,
        filePath: 'part_001.opus',
        startMs: 0,
        endMs: 300000,
      )))
          .isOk,
      isTrue,
    );

    final s1 = TranscriptSentence(
      id: const SentenceId('x1'),
      recordingId: rid,
      segmentId: sid,
      text: 'Ein Prozess ist ein Programm in Ausführung.',
      startMs: 1000,
      endMs: 4000,
      confidence: 0.95,
      audioRef: const AudioRef(segmentId: sid, offsetMs: 1000),
    );
    final s2 = TranscriptSentence(
      id: const SentenceId('x2'),
      recordingId: rid,
      segmentId: sid,
      text: 'Round Robin nutzt ein festes Zeitquantum von 20 Millisekunden.',
      startMs: 5000,
      endMs: 8000,
      confidence: 0.4,
      audioRef: const AudioRef(segmentId: sid, offsetMs: 5000),
      isUncertain: true,
    );
    expect((await tx.upsertSentences([s1, s2])).isOk, isTrue);

    // Lesen (nach startMs sortiert)
    final read = (await tx.byRecording(rid)).valueOrNull!;
    expect(read.length, 2);
    expect(read.first.text, contains('Prozess'));
    expect(read.last.isUncertain, isTrue);

    // FTS-Suche findet den passenden Satz + Audioref (für Sprung)
    final hits = (await tx.search('Zeitquantum')).valueOrNull!;
    expect(hits.length, 1);
    expect(hits.first.sentenceId.value, 'x2');
    expect(hits.first.audioRef.offsetMs, 5000);

    // Idempotenz: erneutes Upsert überschreibt, kein Duplikat
    expect((await tx.upsertSentences([s1])).isOk, isTrue);
    expect((await tx.byRecording(rid)).valueOrNull!.length, 2);

    // Löschen des Projekts
    expect((await projects.delete(pid)).isOk, isTrue);
    expect((await projects.byId(pid)).valueOrNull, isNull);
  });
}
