/// RETRIEVAL an einem ECHTEN Transkript — mit ehrlichem Blick auf die Grenze.
///
/// Das Retrieval ist die Schwachstelle des Chats, nicht das Grounding: Was hier
/// nicht gefunden wird, existiert für die Antwort nicht. Deshalb prüft dieser
/// Test **beide** Richtungen an echtem Material (164 Sätze aus einer echten
/// Vorlesungsaufnahme, per whisper.cpp transkribiert):
///
/// 1. Fragen, deren Wortlaut im Transkript vorkommt → muss finden.
/// 2. Fragen, deren **Thema** besprochen wird, deren **Wörter** aber nicht
///    fallen → hier zeigt sich die bekannte FTS-Schwäche. Der Test hält fest,
///    was tatsächlich passiert, statt es zu beschönigen.
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter_test/flutter_test.dart';

const _rec = RecordingId('rec-vorlesung');
String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';
String get _audio => '$_cache/audio/slice_10min.wav';
String get _whisper {
  final cuda = '$_cache/whisper.cpp/build-cuda/bin/whisper-cli';
  return File(cuda).existsSync()
      ? cuda
      : '$_cache/whisper.cpp/build/bin/whisper-cli';
}

void main() {
  final bereit = File(_audio).existsSync() &&
      File(_whisper).existsSync() &&
      File('$_cache/models/ggml-large-v3-turbo.bin').existsSync();

  late Directory tmp;
  late EchoNoteDatabase db;
  late TranscriptRetrieval retrieval;
  late List<TranscriptSentence> alle;

  setUpAll(() async {
    if (!bereit) return;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_ret_');
    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));

    // --- echtes Transkript erzeugen, nicht erfinden ---
    final out = '${tmp.path}/tx';
    final r = await Process.run(_whisper, [
      '-m', '$_cache/models/ggml-large-v3-turbo.bin',
      '-f', _audio,
      '-l', 'de', '-t', '8', '-ojf', '-of', out,
      '-nth', '0.6', '-lpt', '-1.0', '-et', '2.4', '-ml', '60', '-sow',
      '--vad', '-vm', '$_cache/models/ggml-silero-v5.1.2.bin',
    ]);
    expect(r.exitCode, 0, reason: 'Transkription fehlgeschlagen');

    final json = jsonDecode(File('$out.json').readAsStringSync())
        as Map<String, dynamic>;
    final segs = (json['transcription'] as List).cast<Map<String, dynamic>>();

    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p1'),
      name: 'Philosophie',
      createdAt: DateTime(2026),
      storagePath: tmp.path,
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: _rec,
      projectId: const ProjectId('p1'),
      title: 'Mittelalterliche Philosophie, Sitzung 1',
      startedAt: DateTime(2026),
      status: RecordingStatus.done,
    ));
    await DriftSegmentRepository(db).upsert(Segment(
      id: const SegmentId('s1'),
      recordingId: _rec,
      index: 1,
      filePath: _audio,
      startMs: 0,
      endMs: 600000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));

    alle = [
      for (var i = 0; i < segs.length; i++)
        TranscriptSentence(
          id: SentenceId('x$i'),
          recordingId: _rec,
          segmentId: const SegmentId('s1'),
          text: (segs[i]['text'] as String).trim(),
          startMs: i * 3000,
          endMs: i * 3000 + 2500,
          confidence: 0.9,
          audioRef: AudioRef(segmentId: const SegmentId('s1'), offsetMs: i * 3000),
          model: 'whisper-large-v3-turbo',
        ),
    ];
    await DriftTranscriptRepository(db).upsertSentences(alle);
    retrieval = TranscriptRetrieval(transcripts: DriftTranscriptRepository(db));
  });

  tearDownAll(() async {
    if (!bereit) return;
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  Future<RetrievalResult> frage(String q) async {
    final r = await retrieval.forQuestion(question: q, recording: _rec);
    return r.valueOrNull!;
  }

  void zeige(String frage, RetrievalResult r) {
    // ignore: avoid_print
    print('\nFRAGE: $frage\n  Begriffe: ${r.terms.join(", ")}\n'
        '  Treffer: ${r.hits.length}, Sätze im Prompt: ${r.passages.length}');
    for (final s in r.passages.take(3)) {
      // ignore: avoid_print
      print('    · ${s.text}');
    }
  }

  group('Begriffe aus der Frage', () {
    test('Füllwörter fallen raus, Inhaltswörter bleiben', () {
      expect(extractSearchTerms('Was hat er über die Klausur gesagt?'),
          ['klausur']);
      expect(
        extractSearchTerms('Welche mittelalterlichen Philosophen wurden genannt?'),
        ['mittelalterlichen', 'philosophen', 'genannt'],
      );
      // Ohne Inhaltswort bleibt nichts — und das ist richtig so.
      expect(extractSearchTerms('Was war das denn?'), isEmpty);
    });
  });

  group('Wortlaut trifft — das Retrieval findet', () {
    test('„Welche mittelalterlichen Philosophen wurden genannt?"', () async {
      final r = await frage('Welche mittelalterlichen Philosophen wurden genannt?');
      zeige('Welche mittelalterlichen Philosophen wurden genannt?', r);

      expect(r.isEmpty, isFalse);
      final text = r.passages.map((s) => s.text).join(' ').toLowerCase();
      expect(text, contains('philosoph'));

      // Wie viele der tatsächlich genannten Namen sind im Fundmaterial? Diese
      // Zahl ist der eigentliche Messwert: Das Retrieval findet die Stelle, an
      // der das Thema BENANNT wird — die ANTWORTEN stehen in den Sätzen danach
      // und enthalten die Suchbegriffe nicht mehr.
      const namen = ['eckart', 'thomas', 'plotin', 'arabi', 'cousanes'];
      final gefunden = namen.where(text.contains).toList();
      // ignore: avoid_print
      print('  → genannte Philosophen im Fundmaterial: '
          '${gefunden.length}/${namen.length} (${gefunden.join(", ")})');
      expect(gefunden, isNotEmpty,
          reason: 'ohne einen einzigen Namen wäre keine Antwort belegbar');
    }, skip: bereit ? false : 'Modelle/Audio fehlen');

    test('„Worüber wird die Vorlesung im Sommersemester gehen?"', () async {
      final r = await frage('Worüber wird die Vorlesung im Sommersemester gehen?');
      zeige('Worüber wird die Vorlesung im Sommersemester gehen?', r);
      expect(r.isEmpty, isFalse);
      expect(r.passages.map((s) => s.text).join(' ').toLowerCase(),
          contains('sommersemester'));
    }, skip: bereit ? false : 'Modelle/Audio fehlen');
  });

  group('DIE ALLTAGSSCHWÄCHE: Thema besprochen, Wörter fallen nicht', () {
    // Diese Tests behaupten NICHT, dass FTS das finden muss. Sie halten fest,
    // was wirklich passiert — damit die Entscheidung über semantische Suche
    // auf einer Messung beruht und nicht auf einem Gefühl.

    test('„Welchen Vergleich mit einem Film hat er gebracht?" — Star Wars',
        () async {
      // Im Transkript: „die gleiche Rolle wie die neuen Folgen der Krieg der
      // Sterne". Die Wörter „Film" und „Star Wars" fallen NIE.
      final r = await frage('Welchen Vergleich mit einem Film hat er gebracht?');
      zeige('Welchen Vergleich mit einem Film hat er gebracht?', r);

      final text = r.passages.map((s) => s.text).join(' ').toLowerCase();
      // Genau die Stelle prüfen, nicht irgendeine mit ähnlichen Wörtern: Der
      // Satz lautet „… wie die neuen Folgen der Krieg der Sterne".
      final gefunden = text.contains('sterne');
      // ignore: avoid_print
      print('  → Star-Wars-Stelle gefunden? $gefunden');
      expect(r.terms, contains('vergleich'));
    }, skip: bereit ? false : 'Modelle/Audio fehlen');

    test('„Wie viel Geld hat er ausgelobt?" — im Transkript steht „ein Euro"',
        () async {
      // „Geld", „ausgelobt", „Belohnung", „Preis" kommen NICHT vor.
      final r = await frage('Wie viel Geld hat er ausgelobt?');
      zeige('Wie viel Geld hat er ausgelobt?', r);

      final text = r.passages.map((s) => s.text).join(' ').toLowerCase();
      final gefunden = text.contains('euro');
      // ignore: avoid_print
      print('  → Euro-Stelle gefunden? $gefunden');
    }, skip: bereit ? false : 'Modelle/Audio fehlen');

    test('„Wann endet die Epoche?" — besprochen als „Zerfall des Imperiums"',
        () async {
      final r = await frage('Wann endet die Epoche?');
      zeige('Wann endet die Epoche?', r);
      // ignore: avoid_print
      print('  → Begriffe: ${r.terms} · Treffer: ${r.hits.length}');
    }, skip: bereit ? false : 'Modelle/Audio fehlen');
  });

  group('Nichts gefunden ist ein normaler Ausgang', () {
    test('Frage zu einem Thema, das gar nicht vorkommt', () async {
      final r = await frage('Was wurde über Quantencomputer und Kryptographie gesagt?');
      zeige('Was wurde über Quantencomputer und Kryptographie gesagt?', r);
      expect(r.isEmpty, isTrue,
          reason: 'lieber nichts als etwas Zusammengesuchtes — das LLM darf '
              'in diesem Fall gar nicht erst starten');
      expect(r.terms, isNotEmpty,
          reason: 'die Begriffe gehören in die Antwort, damit man sieht, '
              'wonach gesucht wurde');
    }, skip: bereit ? false : 'Modelle/Audio fehlen');
  });
}
