/// M5-ABNAHME: deutsche Volltextsuche (Entscheidung 9).
///
/// Fixtures sind echte deutsche Vorlesungssätze mit Umlauten und Komposita —
/// nicht `foo`/`bar`. Nur daran zeigt sich, ob die Tokenisierung wirklich trägt.
library;

import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:test/test.dart';

/// Echte deutsche Sätze: Umlaute, ß und mehrere Komposita.
const _fixtures = <(String, String)>[
  ('x1', 'Round Robin nutzt ein festes Zeitquantum von 20 Millisekunden.'),
  ('x2', 'Die Präzision der Messung war für das Ergebnis entscheidend.'),
  ('x3', 'Über den Kontextwechsel sprachen wir in der letzten Sitzung.'),
  ('x4', 'Das Betriebssystem verwaltet die Speicherverwaltung selbst.'),
  ('x5', 'Ein Prozess ist ein Programm in Ausführung.'),
  ('x6', 'Die Maßeinheit für die Größe war nicht eindeutig.'),
];

void main() {
  late EchoNoteDatabase db;
  late DriftTranscriptRepository transcripts;

  Future<void> seed() async {
    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p1'),
      name: 'P',
      createdAt: DateTime(2026),
      storagePath: '/tmp',
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: const RecordingId('r1'),
      projectId: const ProjectId('p1'),
      title: 'R',
      startedAt: DateTime(2026),
    ));
    await DriftSegmentRepository(db).upsert(const Segment(
      id: SegmentId('s1'),
      recordingId: RecordingId('r1'),
      index: 1,
      filePath: 'part_0001.opus',
      startMs: 300000,
      endMs: 600000,
      finalized: true,
    ));

    var offset = 0;
    await transcripts.upsertSentences([
      for (final (id, text) in _fixtures)
        TranscriptSentence(
          id: SentenceId(id),
          recordingId: const RecordingId('r1'),
          segmentId: const SegmentId('s1'),
          text: text,
          startMs: 300000 + (offset += 1000),
          endMs: 300000 + offset + 900,
          confidence: 0.9,
          audioRef: AudioRef(segmentId: const SegmentId('s1'), offsetMs: offset),
        ),
    ]);
  }

  setUp(() async {
    db = EchoNoteDatabase.memory();
    transcripts = DriftTranscriptRepository(db);
    await seed();
  });
  tearDown(() => db.close());

  Future<List<String>> ids(String q) async =>
      (await transcripts.search(q)).valueOrNull!.map((h) => h.sentenceId.value).toList();

  group('Umlaute / Diakritika', () {
    test('ohne Umlaut getippt findet mit Umlaut', () async {
      expect(await ids('Prazision'), contains('x2'));
      expect(await ids('Uber'), contains('x3'));
      expect(await ids('Ausfuhrung'), contains('x5'));
    });

    test('mit Umlaut getippt findet ebenfalls', () async {
      expect(await ids('Präzision'), contains('x2'));
      expect(await ids('Über'), contains('x3'));
    });

    test('Groß-/Kleinschreibung ist egal', () async {
      expect(await ids('präzision'), contains('x2'));
      expect(await ids('PRÄZISION'), contains('x2'));
    });
  });

  group('Komposita (der eigentliche Gehalt von M5)', () {
    test('Wortteil findet das Kompositum', () async {
      expect(await ids('Quantum'), contains('x1'),
          reason: '„Quantum" muss „Zeitquantum" finden');
      expect(await ids('wechsel'), contains('x3'),
          reason: '„wechsel" muss „Kontextwechsel" finden');
      expect(await ids('verwaltung'), contains('x4'),
          reason: '„verwaltung" muss „Speicherverwaltung" finden');
    });

    test('Wortanfang findet das Kompositum ebenfalls', () async {
      expect(await ids('Zeit'), contains('x1'));
      expect(await ids('Betrieb'), contains('x4'));
    });

    test('Kompositum-Teil MIT Umlaut-Faltung', () async {
      // Kombiniert beide Mechanismen: Substring + Diakritika.
      expect(await ids('Grosse'), isNot(contains('x6')),
          reason: 'ß wird bewusst NICHT gefaltet — dokumentierte v1-Grenze');
      expect(await ids('Größe'), contains('x6'));
    });
  });

  group('Rangfolge: Worttreffer vor Substringtreffer', () {
    test('exakter Worttreffer steht über dem Kompositum-Treffer', () async {
      // „Prozess" kommt als ganzes Wort in x5 vor. Zusätzlich enthält kein
      // anderer Satz es — daher einen Satz ergänzen, der es nur als Teil hat.
      await transcripts.upsertSentences([
        const TranscriptSentence(
          id: SentenceId('x7'),
          recordingId: RecordingId('r1'),
          segmentId: SegmentId('s1'),
          text: 'Die Prozessverwaltung ist Aufgabe des Kernels.',
          startMs: 400000,
          endMs: 401000,
          confidence: 0.9,
          audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 100000),
        ),
      ]);

      final hits = (await transcripts.search('Prozess')).valueOrNull!;
      final order = hits.map((h) => h.sentenceId.value).toList();

      expect(order, containsAll(['x5', 'x7']));
      expect(order.indexOf('x5'), lessThan(order.indexOf('x7')),
          reason: 'exaktes Wort „Prozess" (x5) muss vor „Prozessverwaltung" '
              '(x7) stehen — sonst verdrängt das Kompositum den echten Treffer');
      // Und der Score bildet das ab.
      final x5 = hits.firstWhere((h) => h.sentenceId.value == 'x5');
      final x7 = hits.firstWhere((h) => h.sentenceId.value == 'x7');
      expect(x5.score, greaterThan(x7.score));
    });

    test('keine Duplikate, wenn ein Satz in beiden Indizes trifft', () async {
      final hits = (await transcripts.search('Zeitquantum')).valueOrNull!;
      final idsFound = hits.map((h) => h.sentenceId.value).toList();
      expect(idsFound.where((i) => i == 'x1'), hasLength(1),
          reason: 'Wort- UND Substringindex treffen — trotzdem nur ein Ergebnis');
    });
  });

  group('Treffer trägt den Rücksprung', () {
    test('SearchHit liefert audioRef für den Sprung (M4-Pfad)', () async {
      final hit = (await transcripts.search('Zeitquantum')).valueOrNull!.first;
      expect(hit.audioRef.segmentId.value, 's1');
      expect(hit.audioRef.offsetMs, greaterThan(0));
      expect(hit.snippet, isNotEmpty);
      expect(hit.recordingId.value, 'r1');
    });

    test('Snippet markiert die Fundstelle', () async {
      final hit = (await transcripts.search('Präzision')).valueOrNull!.first;
      expect(hit.snippet, contains('['));
      expect(hit.snippet, contains(']'));
    });
  });

  group('Robustheit der Eingabe', () {
    test('Sonderzeichen sind Suchtext, keine FTS5-Syntax', () async {
      // Ohne Quoting wären das Syntaxfehler statt Suchen.
      for (final q in ['Ein-/Ausgabe', 'a"b', 'foo*', 'AND', '(', '""']) {
        final r = await transcripts.search(q);
        expect(r.isOk, isTrue, reason: 'Eingabe „$q" darf nicht crashen');
      }
    });

    test('leere Eingabe liefert leere Trefferliste', () async {
      expect((await transcripts.search('')).valueOrNull, isEmpty);
      expect((await transcripts.search('   ')).valueOrNull, isEmpty);
    });

    test('kurze Begriffe (< 3 Zeichen) funktionieren über die Wortsuche',
        () async {
      await transcripts.upsertSentences([
        const TranscriptSentence(
          id: SentenceId('x8'),
          recordingId: RecordingId('r1'),
          segmentId: SegmentId('s1'),
          text: 'Die KI erkennt das Muster.',
          startMs: 500000,
          endMs: 501000,
          confidence: 0.9,
          audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 200000),
        ),
      ]);
      expect(await ids('KI'), contains('x8'),
          reason: 'trigram kann < 3 Zeichen nicht — die Wortsuche muss es tragen');
    });
  });

  group('Index-Konsistenz (Crash-Safety auf Suchebene)', () {
    Future<int> countIn(String table) async {
      final rows = await db
          .customSelect('SELECT count(*) AS c FROM $table')
          .getSingle();
      return rows.read<int>('c');
    }

    test('beide Indizes tragen nach dem Schreiben denselben Bestand', () async {
      final sentences = await countIn('sentences');
      expect(await countIn('sentences_fts'), sentences);
      expect(await countIn('sentences_trigram'), sentences);
    });

    test('Ersetzen eines Segments hält beide Indizes gleichauf', () async {
      await transcripts.replaceSegmentSentences(const SegmentId('s1'), [
        const TranscriptSentence(
          id: SentenceId('neu'),
          recordingId: RecordingId('r1'),
          segmentId: SegmentId('s1'),
          text: 'Vollständig neuer Inhalt nach der Wiederholung.',
          startMs: 300000,
          endMs: 301000,
          confidence: 0.9,
          audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 0),
        ),
      ]);

      expect(await countIn('sentences'), 1);
      expect(await countIn('sentences_fts'), 1);
      expect(await countIn('sentences_trigram'), 1);
      // Alte Inhalte sind aus BEIDEN Indizes verschwunden.
      expect(await ids('Zeitquantum'), isEmpty);
      expect(await ids('Quantum'), isEmpty);
      expect(await ids('Wiederholung'), contains('neu'));
    });

    test('Schreibfehler mittendrin lässt KEINEN Index halb aktualisiert',
        () async {
      final sentencesBefore = await countIn('sentences');
      final ftsBefore = await countIn('sentences_fts');
      final trigramBefore = await countIn('sentences_trigram');

      // Fehler mitten im Schreibvorgang erzwingen — das ist, was ein
      // Schreibfehler/Absturz an dieser Stelle bewirkt. Der erste Satz ist
      // gültig und wird geschrieben, der zweite sprengt die Transaktion.
      await db.customStatement('''
        CREATE TRIGGER fail_on_sentinel BEFORE INSERT ON sentences
        WHEN NEW.content LIKE '%SPRENGSATZ%'
        BEGIN SELECT RAISE(ABORT, 'simulierter Schreibfehler'); END
      ''');
      addTearDown(() => db.customStatement('DROP TRIGGER IF EXISTS fail_on_sentinel'));

      final r = await transcripts.upsertSentences([
        const TranscriptSentence(
          id: SentenceId('gut'),
          recordingId: RecordingId('r1'),
          segmentId: SegmentId('s1'),
          text: 'Dieser Satz wäre für sich genommen in Ordnung.',
          startMs: 310000,
          endMs: 311000,
          confidence: 0.9,
          audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 10000),
        ),
        const TranscriptSentence(
          id: SentenceId('kaputt'),
          recordingId: RecordingId('r1'),
          segmentId: SegmentId('s1'),
          text: 'Dieser SPRENGSATZ bricht die Transaktion ab.',
          startMs: 320000,
          endMs: 321000,
          confidence: 0.9,
          audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 20000),
        ),
      ]);

      expect(r.isErr, isTrue, reason: 'die Transaktion muss scheitern');

      // Der Kern: Satz und BEIDE Indizes sind gemeinsam zurückgerollt. Läge der
      // Index-Schreibpfad außerhalb der Transaktion, stünde hier jetzt ein
      // Indexeintrag ohne zugehörigen Satz — die Suche fände Geister.
      expect(await countIn('sentences'), sentencesBefore);
      expect(await countIn('sentences_fts'), ftsBefore);
      expect(await countIn('sentences_trigram'), trigramBefore);
      expect(await ids('Ordnung'), isEmpty,
          reason: 'ein zurückgerollter Satz darf in keinem Index auftauchen');
    });
  });
}
