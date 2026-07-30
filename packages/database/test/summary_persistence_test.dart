/// M7: Die Zusammenfassung wird **mit ihren Belegen** gespeichert (Schema v5).
///
/// Bis v4 lag in `summaries.content` nur Fließtext. Damit wäre der Export genau
/// das geworden, was M6 verhindern soll: eine glatte Zusammenfassung ohne
/// Nachweis. Geprüft wird deshalb nicht „irgendetwas kommt zurück", sondern:
/// Kommt die **Belegkette** zurück — echte Sätze samt Zeitstempel und
/// `audio_ref` — und hält sie auch dann, wenn gelöscht wird?
library;

import 'package:drift/drift.dart' show Migrator;
// Nur die Repositories/Helfer — die Entitäten kommen aus `domain`, sonst
// kollidieren die gleichnamigen Drift-Datenklassen.
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftSummaryRepository,
        DriftTranscriptRepository,
        upgradeToGroundedSummaries;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:test/test.dart';

void main() {
  late EchoNoteDatabase db;
  late DriftSummaryRepository summaries;
  late DriftTranscriptRepository transcripts;

  Future<int> countIn(String table) async =>
      (await db.customSelect('SELECT count(*) AS c FROM $table').getSingle())
          .read<int>('c');

  TranscriptSentence sentence(int i, {bool uncertain = false}) =>
      TranscriptSentence(
        id: SentenceId('x$i'),
        recordingId: const RecordingId('r1'),
        segmentId: const SegmentId('s1'),
        text: 'Satz $i über das Zeitquantum und seine Präzision.',
        startMs: i * 10000,
        endMs: i * 10000 + 4000,
        confidence: uncertain ? 0.3 : 0.95,
        audioRef: AudioRef(segmentId: const SegmentId('s1'), offsetMs: i * 1000),
        isUncertain: uncertain,
        model: 'whisper-large-v3-turbo',
      );

  Summary summaryWith({
    List<GroundedClaim> claims = const [],
    List<RejectedClaim> rejected = const [],
    List<UnprocessedSection> gaps = const [],
  }) =>
      Summary(
        id: const SummaryId('sum1'),
        recordingId: const RecordingId('r1'),
        createdAt: DateTime(2026, 7, 30),
        result: GroundingResult(
          accepted: claims,
          rejected: rejected,
          summaryRejected: false,
        ),
        gaps: gaps,
        model: 'qwen2.5-7b-instruct-q4',
      );

  setUp(() async {
    db = EchoNoteDatabase.memory();
    summaries = DriftSummaryRepository(db);
    transcripts = DriftTranscriptRepository(db);

    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p1'),
      name: 'Vorlesung',
      createdAt: DateTime(2026),
      storagePath: '/tmp',
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: const RecordingId('r1'),
      projectId: const ProjectId('p1'),
      title: 'Sitzung',
      startedAt: DateTime(2026),
    ));
    await DriftSegmentRepository(db).upsert(const Segment(
      id: SegmentId('s1'),
      recordingId: RecordingId('r1'),
      index: 1,
      filePath: 'part_0001.opus',
      startMs: 0,
      endMs: 300000,
      finalized: true,
    ));
    await transcripts
        .upsertSentences([sentence(1), sentence(2), sentence(3, uncertain: true)]);
  });
  tearDown(() => db.close());

  group('Belegkette überlebt das Speichern', () {
    test('Aussagen kommen mit ECHTEN Quellsätzen zurück, nicht mit Nummern',
        () async {
      await summaries.upsert(summaryWith(claims: [
        GroundedClaim(
          text: 'Das Zeitquantum verlangt Präzision.',
          sources: [sentence(1), sentence(2)],
          isUncertain: false,
        ),
      ]));

      final loaded =
          (await summaries.byRecording(const RecordingId('r1'))).valueOrNull;
      final claim = loaded!.result.accepted.single;

      expect(claim.sources, hasLength(2));
      expect(claim.sources.first.text, contains('Satz 1'));
      // Der eigentliche Punkt: Der Beleg trägt die Sprunginformation. Ohne
      // `audio_ref` und Zeitstempel wäre er im Export eine bloße Behauptung.
      expect(claim.sources.first.startMs, 10000);
      expect(claim.sources.first.audioRef.segmentId, const SegmentId('s1'));
      expect(claim.sources.first.audioRef.offsetMs, 1000);
      expect(claim.sources.last.id, const SentenceId('x2'));
    });

    test('Reihenfolge von Aussagen und Belegen bleibt erhalten', () async {
      await summaries.upsert(summaryWith(claims: [
        GroundedClaim(text: 'Erste.', sources: [sentence(2)], isUncertain: false),
        GroundedClaim(
          text: 'Zweite.',
          sources: [sentence(3, uncertain: true), sentence(1)],
          isUncertain: true,
        ),
      ]));

      final loaded =
          (await summaries.byRecording(const RecordingId('r1'))).valueOrNull;
      expect(loaded!.result.accepted.map((c) => c.text), ['Erste.', 'Zweite.']);
      expect(
        loaded.result.accepted.last.sources.map((s) => s.id.value),
        ['x3', 'x1'],
        reason: 'die Reihenfolge der Belege ist die des Modells, nicht die der '
            'Satz-IDs',
      );
    });

    test('geerbte Unsicherheit geht nicht verloren', () async {
      await summaries.upsert(summaryWith(claims: [
        GroundedClaim(
          text: 'Stützt sich auf eine unsichere Passage.',
          sources: [sentence(3, uncertain: true)],
          isUncertain: true,
        ),
      ]));

      final loaded =
          (await summaries.byRecording(const RecordingId('r1'))).valueOrNull;
      expect(loaded!.result.accepted.single.isUncertain, isTrue,
          reason: 'ginge sie verloren, sähe die Aussage im Export sicherer aus '
              'als sie ist');
      expect(loaded.result.accepted.single.sources.single.isUncertain, isTrue);
    });

    test('verworfene Aussagen und Fehlstellen bleiben erhalten', () async {
      await summaries.upsert(summaryWith(
        claims: [
          GroundedClaim(
            text: 'Belegt.',
            sources: [sentence(1)],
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
        gaps: const [
          UnprocessedSection(
            firstSentenceNumber: 41,
            lastSentenceNumber: 84,
            reason: 'Ausgabe abgeschnitten',
          ),
        ],
      ));

      final loaded =
          (await summaries.byRecording(const RecordingId('r1'))).valueOrNull;
      expect(loaded!.result.rejected.single.reason,
          RejectionReason.unsupportedFact);
      expect(loaded.result.rejected.single.offendingToken, '22');
      expect(loaded.isIncomplete, isTrue,
          reason: 'eine unvollständige Zusammenfassung darf nach dem Neuladen '
              'nicht als vollständig dastehen');
      expect(loaded.gaps.single.firstSentenceNumber, 41);
      expect(loaded.gaps.single.lastSentenceNumber, 84);
    });

    test('ein neuer Lauf ERSETZT den alten vollständig', () async {
      await summaries.upsert(summaryWith(claims: [
        GroundedClaim(text: 'Alt.', sources: [sentence(1)], isUncertain: false),
      ], gaps: const [
        UnprocessedSection(
            firstSentenceNumber: 1, lastSentenceNumber: 2, reason: 'alt'),
      ]));
      await summaries.upsert(summaryWith(claims: [
        GroundedClaim(text: 'Neu.', sources: [sentence(2)], isUncertain: false),
      ]));

      final loaded =
          (await summaries.byRecording(const RecordingId('r1'))).valueOrNull;
      expect(loaded!.result.accepted.map((c) => c.text), ['Neu.'],
          reason: 'blieben Aussagen des vorigen Laufs stehen, mischten sich '
              'zwei verschiedene Ergebnisse');
      expect(loaded.gaps, isEmpty);
      expect(await countIn('summary_claims'), 1);
      expect(await countIn('summary_gaps'), 0);
    });
  });

  group('Belege können nicht ins Leere zeigen', () {
    test('Beleg auf einen unbekannten Satz wird abgelehnt', () async {
      final r = await summaries.upsert(summaryWith(claims: [
        GroundedClaim(
          text: 'Zitiert einen Satz, den es nicht gibt.',
          sources: [
            TranscriptSentence(
              id: const SentenceId('gibt-es-nicht'),
              recordingId: const RecordingId('r1'),
              segmentId: const SegmentId('s1'),
              text: 'Phantom.',
              startMs: 0,
              endMs: 1,
              confidence: 0.9,
              audioRef: const AudioRef(segmentId: SegmentId('s1'), offsetMs: 0),
            ),
          ],
          isUncertain: false,
        ),
      ]));
      expect(r.isErr, isTrue);
      // Und es bleibt kein halber Bestand zurück — die Transaktion hält.
      expect(await countIn('summaries'), 0);
      expect(await countIn('summary_claims'), 0);
    });

    test('GELÖSCHTER QUELLSATZ nimmt die Aussage mit — nicht nur den Beleg',
        () async {
      await summaries.upsert(summaryWith(claims: [
        GroundedClaim(
          text: 'Stützt sich auf Satz 1 und 2.',
          sources: [sentence(1), sentence(2)],
          isUncertain: false,
        ),
        GroundedClaim(
          text: 'Stützt sich nur auf Satz 3.',
          sources: [sentence(3, uncertain: true)],
          isUncertain: true,
        ),
      ]));
      expect(await countIn('summary_claims'), 2);

      // Ein einzelner Satz verschwindet (Korrektur, Teil-Löschung, Neulauf der
      // Transkription eines Segments).
      await db.customStatement("DELETE FROM sentences WHERE id = 'x1'");

      // Geprüft wurde gegen genau diese Satzmenge. Fehlt ein Teil davon, ist
      // die Aussage nicht mehr in der geprüften Form belegt — sie muss fallen,
      // nicht mit weniger Quellen weiterleben.
      expect(await countIn('summary_claims'), 1,
          reason: 'eine Aussage mit teilweise fehlenden Belegen sähe unverändert '
              'belegt aus, wäre es aber nicht');
      expect(await countIn('summary_claim_sources'), 1);

      final loaded =
          (await summaries.byRecording(const RecordingId('r1'))).valueOrNull;
      expect(loaded!.result.accepted.map((c) => c.text),
          ['Stützt sich nur auf Satz 3.']);
      expect(loaded.result.accepted.single.sources, hasLength(1),
          reason: 'keine belegfreie Aussage bleibt übrig');
    });

    test('Aufnahme löschen räumt Zusammenfassung samt Belegen ab', () async {
      await summaries.upsert(summaryWith(
        claims: [
          GroundedClaim(
            text: 'Belegt.',
            sources: [sentence(1)],
            isUncertain: false,
          ),
        ],
        rejected: const [
          RejectedClaim(text: 'Verworfen.', reason: RejectionReason.invalidReference),
        ],
        gaps: const [
          UnprocessedSection(
              firstSentenceNumber: 5, lastSentenceNumber: 9, reason: 'kaputt'),
        ],
      ));

      await db.customStatement("DELETE FROM recordings WHERE id = 'r1'");

      expect(await countIn('summaries'), 0);
      expect(await countIn('summary_claims'), 0);
      expect(await countIn('summary_claim_sources'), 0);
      expect(await countIn('summary_rejections'), 0);
      expect(await countIn('summary_gaps'), 0);
    });
  });

  group('Migration v4→v5', () {
    test('bestehende Datenbank bekommt die Belegtabellen samt Trigger',
        () async {
      // v4-Zustand nachbilden: Belegtabellen und Trigger gibt es noch nicht,
      // eine Zusammenfassung liegt als reiner Fließtext vor.
      await db.customStatement('DROP TRIGGER IF EXISTS summary_claims_ad_source');
      for (final t in const [
        'summary_claim_sources',
        'summary_claims',
        'summary_rejections',
        'summary_gaps',
      ]) {
        await db.customStatement('DROP TABLE IF EXISTS $t');
      }
      await db.customStatement(
        "INSERT INTO summaries (id, recording_id, content, created_at) "
        "VALUES ('alt', 'r1', 'Alte Zusammenfassung als Fließtext.', 0)",
      );

      // --- Echten Migrationsschritt ausführen, keine Kopie der Schrittfolge ---
      await upgradeToGroundedSummaries(Migrator(db), db);

      expect(await countIn('summary_claims'), 0);
      // Der Altbestand bleibt stehen — ohne erfundene Belege.
      expect(await countIn('summaries'), 1);

      // Der Trigger ist mitgekommen und wirkt: Aussage fällt mit ihrem Beleg.
      await db.customStatement(
        "INSERT INTO summary_claims (id, summary_id, position, content, "
        "is_uncertain) VALUES ('c1', 'alt', 0, 'Aussage.', 0)",
      );
      await db.customStatement(
        "INSERT INTO summary_claim_sources (claim_id, sentence_id, position) "
        "VALUES ('c1', 'x1', 0)",
      );
      await db.customStatement("DELETE FROM sentences WHERE id = 'x1'");
      expect(await countIn('summary_claims'), 0,
          reason: 'ohne Trigger bliebe hier eine belegfreie Aussage zurück');
    });
  });
}
