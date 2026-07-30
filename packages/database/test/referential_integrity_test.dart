/// M5.5-ABNAHME: Referenz-Integrität (Schema v4).
///
/// Zwei getrennte Zusagen, die beide bewiesen werden müssen:
/// 1. **Künftige** Waisen entstehen nicht mehr (Fremdschlüssel + CASCADE, und der
///    Cascade reicht per Trigger bis in die virtuellen FTS-Tabellen).
/// 2. **Bestehende** Waisen werden bei der Migration aktiv entfernt — sonst würde
///    das Privacy-Loch sauber ins neue Schema mitwandern.
library;

import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftTranscriptRepository,
        DriftSummaryRepository,
        purgeOrphans;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:test/test.dart';

void main() {
  late EchoNoteDatabase db;
  late DriftTranscriptRepository transcripts;
  late DriftProjectRepository projects;

  Future<int> countIn(String table) async => (await db
          .customSelect('SELECT count(*) AS c FROM $table')
          .getSingle())
      .read<int>('c');

  Future<List<String>> ids(String q) async => (await transcripts.search(q))
      .valueOrNull!
      .map((h) => h.sentenceId.value)
      .toList();

  /// Vollständiger Bestand: Projekt → Aufnahme → Segment → Satz + Summary.
  Future<void> seed({String p = 'p1', String r = 'r1', String s = 's1'}) async {
    await projects.create(Project(
      id: ProjectId(p),
      name: 'Vorlesung',
      createdAt: DateTime(2026),
      storagePath: '/tmp',
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: RecordingId(r),
      projectId: ProjectId(p),
      title: 'R',
      startedAt: DateTime(2026),
    ));
    await DriftSegmentRepository(db).upsert(Segment(
      id: SegmentId(s),
      recordingId: RecordingId(r),
      index: 1,
      filePath: 'part_0001.opus',
      startMs: 0,
      endMs: 300000,
      finalized: true,
    ));
    final sentence = TranscriptSentence(
      id: SentenceId('${s}_0'),
      recordingId: RecordingId(r),
      segmentId: SegmentId(s),
      // Enthält Kompositum UND Umlaut — deckt alle drei Suchmodi ab.
      text: 'Das Zeitquantum verlangt Präzision.',
      startMs: 1000,
      endMs: 4000,
      confidence: 0.9,
      audioRef: AudioRef(segmentId: SegmentId(s), offsetMs: 1000),
    );
    await transcripts.upsertSentences([sentence]);

    // Die Zusammenfassung hängt seit v5 mit ihren Belegen an den Sätzen —
    // deshalb nach ihnen angelegt.
    await DriftSummaryRepository(db).upsert(Summary(
      id: SummaryId('sum-$r'),
      recordingId: RecordingId(r),
      createdAt: DateTime(2026),
      result: GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Das Zeitquantum verlangt Präzision.',
            sources: [sentence],
            isUncertain: false,
          ),
        ],
        rejected: const [
          RejectedClaim(
            text: 'Die Klausur ist am 22. Mai.',
            reason: RejectionReason.unsupportedFact,
            offendingToken: '22',
          ),
        ],
        summaryRejected: false,
      ),
      gaps: const [
        UnprocessedSection(
          firstSentenceNumber: 40,
          lastSentenceNumber: 80,
          reason: 'Ausgabe abgeschnitten',
        ),
      ],
    ));
  }

  setUp(() async {
    db = EchoNoteDatabase.memory();
    transcripts = DriftTranscriptRepository(db);
    projects = DriftProjectRepository(db);
  });
  tearDown(() => db.close());

  test('Schema trägt mindestens die Referenz-Integrität aus v4', () {
    // Kein Literal: Die Version wandert bei jedem Migrationsschritt weiter,
    // geprüft wird die Untergrenze, ab der die Fremdschlüssel existieren.
    expect(db.schemaVersion, greaterThanOrEqualTo(4));
  });

  group('Künftige Waisen: Fremdschlüssel greifen', () {
    test('Satz mit unbekannter Aufnahme wird abgelehnt', () async {
      await seed();
      final r = await transcripts.upsertSentences([
        const TranscriptSentence(
          id: SentenceId('waise'),
          recordingId: RecordingId('gibt-es-nicht'),
          segmentId: SegmentId('s1'),
          text: 'Dieser Satz hat keine Aufnahme.',
          startMs: 0,
          endMs: 100,
          confidence: 0.9,
          audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 0),
        ),
      ]);
      expect(r.isErr, isTrue,
          reason: 'ohne Fremdschlüssel wäre dieser Satz stillschweigend '
              'angenommen worden');
      expect(await ids('Aufnahme'), isEmpty);
    });

    test('Segment mit unbekannter Aufnahme wird abgelehnt', () async {
      await seed();
      final r = await DriftSegmentRepository(db).upsert(const Segment(
        id: SegmentId('waise'),
        recordingId: RecordingId('gibt-es-nicht'),
        index: 9,
        filePath: 'x.opus',
        startMs: 0,
        endMs: 1000,
      ));
      expect(r.isErr, isTrue);
    });
  });

  group('Löschen räumt vollständig ab (CASCADE + Trigger)', () {
    test('Projekt löschen leert ALLE Kindtabellen UND beide Suchindizes',
        () async {
      await seed();
      expect(await ids('Zeitquantum'), isNotEmpty);

      final del = await projects.delete(const ProjectId('p1'));
      expect(del.isOk, isTrue);

      expect(await countIn('projects'), 0);
      expect(await countIn('recordings'), 0, reason: 'CASCADE');
      expect(await countIn('segments'), 0, reason: 'CASCADE');
      expect(await countIn('sentences'), 0, reason: 'CASCADE');
      expect(await countIn('summaries'), 0, reason: 'CASCADE');
      // Seit v5 hängen an der Zusammenfassung Aussagen, Belege, Verwerfungen
      // und Fehlstellen. Auch sie sind Inhalt der Aufnahme und müssen mitgehen.
      expect(await countIn('summary_claims'), 0, reason: 'CASCADE');
      expect(await countIn('summary_claim_sources'), 0, reason: 'CASCADE');
      expect(await countIn('summary_rejections'), 0, reason: 'CASCADE');
      expect(await countIn('summary_gaps'), 0, reason: 'CASCADE');
      // Der eigentliche Privacy-Punkt: Fremdschlüssel erreichen die virtuellen
      // FTS-Tabellen NICHT — das leisten erst die Trigger.
      expect(await countIn('sentences_fts'), 0, reason: 'Trigger');
      expect(await countIn('sentences_trigram'), 0, reason: 'Trigger');

      // Und in allen drei Suchmodi ist nichts mehr auffindbar.
      expect(await ids('Zeitquantum'), isEmpty, reason: 'Wortsuche');
      expect(await ids('Quantum'), isEmpty, reason: 'Kompositum');
      expect(await ids('Prazision'), isEmpty, reason: 'Umlaut');
    });

    test('nur ein Projekt löschen lässt das andere unberührt', () async {
      await seed();
      await seed(p: 'p2', r: 'r2', s: 's2');
      expect(await countIn('sentences'), 2);

      await projects.delete(const ProjectId('p1'));

      expect(await countIn('projects'), 1);
      expect(await countIn('sentences'), 1);
      expect(await countIn('sentences_fts'), 1);
      expect(await countIn('sentences_trigram'), 1);
      expect(await ids('Zeitquantum'), ['s2_0'],
          reason: 'der Bestand des anderen Projekts bleibt durchsuchbar');
    });

    test('Aufnahme löschen räumt Segmente, Sätze und Indizes ab', () async {
      await seed();
      await db.customStatement("DELETE FROM recordings WHERE id = 'r1'");

      expect(await countIn('segments'), 0);
      expect(await countIn('sentences'), 0);
      expect(await countIn('sentences_fts'), 0);
      expect(await countIn('sentences_trigram'), 0);
    });
  });

  group('Bestehende Waisen: Migration bereinigt den Altbestand', () {
    test('vorab eingepflanzte Waise ist vorher findbar und nach der Migration '
        'in ALLEN drei Suchmodi verschwunden', () async {
      await seed();

      // --- Waise erzeugen, wie sie eine frühere Löschung hinterlassen hat:
      // Aufnahme/Segment/Satz ohne Projekt, samt Indexzeilen.
      // Fremdschlüssel dafür kurz abschalten (v3-Zustand nachbilden).
      await db.customStatement('PRAGMA foreign_keys = OFF');
      await db.customStatement(
        "INSERT INTO recordings (id, project_id, title, started_at) "
        "VALUES ('r-waise', 'p-geloescht', 'Verwaist', 0)",
      );
      await db.customStatement(
        "INSERT INTO segments (id, recording_id, \"index\", file_path, "
        "start_ms, end_ms) VALUES "
        "('s-waise', 'r-waise', 1, 'alt.opus', 0, 1000)",
      );
      await db.customStatement(
        "INSERT INTO sentences (id, recording_id, segment_id, content, "
        "start_ms, end_ms, confidence, audio_segment_id, audio_offset_ms) VALUES "
        "('x-waise', 'r-waise', 's-waise', "
        "'Geheimes Zeitquantum mit Präzision.', 0, 900, 0.9, 's-waise', 0)",
      );
      for (final t in const ['sentences_fts', 'sentences_trigram']) {
        await db.customStatement(
          "INSERT INTO $t(sentence_id, text) "
          "VALUES ('x-waise', 'Geheimes Zeitquantum mit Präzision.')",
        );
      }
      await db.customStatement('PRAGMA foreign_keys = ON');

      // Vorher: die Waise ist in allen drei Modi auffindbar.
      expect(await ids('Zeitquantum'), contains('x-waise'), reason: 'Wortsuche');
      expect(await ids('Quantum'), contains('x-waise'), reason: 'Kompositum');
      expect(await ids('Prazision'), contains('x-waise'), reason: 'Umlaut');

      // --- Migrationsschritt v3→v4 ausführen ---
      // Bewusst die ECHTE Implementierung, nicht eine Kopie der SQL-Folge — und
      // unter denselben Bedingungen wie die reale Migration: Fremdschlüssel sind
      // dabei aus (Drift setzt sie erst in `beforeOpen`, also nach der Migration)
      // und die alten Tabellen tragen noch kein CASCADE. Genau diese Bedingungen
      // decken einen Reihenfolgefehler beim Aufräumen auf; mit aktivem CASCADE
      // würde er verdeckt.
      await db.customStatement('PRAGMA foreign_keys = OFF');
      await purgeOrphans(db);
      await db.customStatement('PRAGMA foreign_keys = ON');

      // Nachher: die Waise ist überall weg …
      expect(await ids('Zeitquantum'), isNot(contains('x-waise')),
          reason: 'Wortsuche darf den Altbestand nicht mehr finden');
      expect(await ids('Quantum'), isNot(contains('x-waise')),
          reason: 'Kompositum-Suche ebenso');
      expect(await ids('Prazision'), isNot(contains('x-waise')),
          reason: 'Umlaut-Suche ebenso');
      expect(await countIn('recordings'), 1);
      expect(await countIn('segments'), 1);

      // … der gültige Bestand bleibt vollständig erhalten.
      expect(await ids('Zeitquantum'), contains('s1_0'));
      expect(await countIn('sentences'), 1);
      expect(await countIn('sentences_fts'), 1);
      expect(await countIn('sentences_trigram'), 1);
    });
  });
}
