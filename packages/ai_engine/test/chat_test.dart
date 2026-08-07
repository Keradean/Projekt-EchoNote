/// Der belegte Chat — Schwerpunkt: **das ehrliche Nein**.
///
/// Ein Chat, der eine plausibel klingende, unbelegte Antwort gibt, verletzt das
/// erste nicht verhandelbare Prinzip. Die Tests hier sind deshalb nach
/// Wichtigkeit geordnet, nicht nach Ablauf: Zuerst die Fälle, in denen NICHTS
/// herauskommen darf, dann erst der Erfolgsfall.
///
/// Das Sprachmodell ist hier ein Skript (`_ScriptedRunner`) — geprüft wird die
/// **Mechanik**, nicht das Modell. Ob ein echtes 7B unter Grammatikzwang
/// tatsächlich schweigt, prüft der Real-Lauf (`chat_real_harness.dart`).
library;

import 'package:echonote_ai_engine/echonote_ai_engine.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:test/test.dart';

const _rec = RecordingId('r1');

TranscriptSentence _s(int i, String text) => TranscriptSentence(
      id: SentenceId('x$i'),
      recordingId: _rec,
      segmentId: const SegmentId('s1'),
      text: text,
      startMs: i * 5000,
      endMs: i * 5000 + 4000,
      confidence: 0.9,
      audioRef: AudioRef(segmentId: const SegmentId('s1'), offsetMs: i * 5000),
    );

final _transkript = <TranscriptSentence>[
  _s(0, 'Heute geht es um Prozesse und Threads im Betriebssystem.'),
  _s(1, 'Ein Prozess hat einen eigenen Adressraum.'),
  _s(2, 'Threads teilen sich den Adressraum ihres Prozesses.'),
  _s(3, 'Der Scheduler entscheidet, welcher Thread als naechstes laeuft.'),
  _s(4, 'Beim Zeitscheibenverfahren bekommt jeder Thread ein Quantum.'),
  _s(5, 'Ist das Quantum abgelaufen, wird umgeschaltet.'),
  _s(6, 'Das Umschalten kostet Zeit, weil Register gesichert werden.'),
  _s(7, 'Damit endet der erste Teil der Vorlesung.'),
];

/// Transkript-Repository mit echter, einfacher Volltextsuche — genug, um das
/// Retrieval zu treiben, ohne eine Datenbank hochzufahren. Die echte
/// FTS5-Variante prüft `apps/desktop/test/retrieval_real_test.dart`.
final class _FakeTranscripts implements TranscriptRepository {
  const _FakeTranscripts(this.sentences);
  final List<TranscriptSentence> sentences;

  @override
  Future<Result<List<TranscriptSentence>>> byRecording(RecordingId r) async =>
      Ok(sentences);

  @override
  Future<Result<List<SearchHit>>> search(String query) async {
    final q = query.toLowerCase();
    return Ok([
      for (final s in sentences)
        if (s.text.toLowerCase().contains(q))
          SearchHit(
            sentenceId: s.id,
            recordingId: s.recordingId,
            snippet: s.text,
            audioRef: s.audioRef,
            score: 1,
          ),
    ]);
  }

  @override
  Future<Result<List<TranscriptSentence>>> bySegment(SegmentId s) async =>
      const Ok([]);
  @override
  Future<Result<void>> replaceSegmentSentences(
          SegmentId s, List<TranscriptSentence> x) async =>
      const Ok(null);
  @override
  Future<Result<void>> upsertSentences(List<TranscriptSentence> x) async =>
      const Ok(null);
}

/// Antwortet nach Drehbuch. Dispatch **am Prompt**, nicht an der
/// Aufrufposition: Ein positionsbasierter Fake verschluckt stillschweigend
/// Ausgaben, sobald sich die Aufrufzahl ändert (M6-Lehre).
final class _ScriptedRunner implements LlamaRunner {
  _ScriptedRunner(this.antwort);
  final String Function(String prompt) antwort;
  final prompts = <String>[];

  @override
  Future<String> run({
    required String prompt,
    required String grammar,
    int maxTokens = 900,
  }) async {
    prompts.add(prompt);
    return antwort(prompt);
  }
}

GroundedChatEngine _engine(String Function(String) antwort,
        {List<TranscriptSentence>? transkript}) =>
    GroundedChatEngine(
      retrieval: TranscriptRetrieval(
        transcripts: _FakeTranscripts(transkript ?? _transkript),
      ),
      runner: _ScriptedRunner(antwort),
    );

void main() {
  group('DAS EHRLICHE NEIN (höchste Priorität)', () {
    test('gar keine Fundstelle → noHits, das Modell wird NICHT gestartet',
        () async {
      final runner = _ScriptedRunner((_) => fail(
          'bei null Fundstellen darf das Sprachmodell gar nicht erst laufen'));
      final engine = GroundedChatEngine(
        retrieval: const TranscriptRetrieval(
          transcripts: _FakeTranscripts([]),
        ),
        runner: runner,
      );

      final a = (await engine.ask(
        question: 'Was wurde über Quantencomputer gesagt?',
        recording: _rec,
      ))
          .valueOrNull!;

      expect(a.outcome, ChatOutcome.noHits);
      expect(a.claims, isEmpty);
      expect(runner.prompts, isEmpty, reason: 'kein Modelllauf ohne Material');
      expect(a.terms, contains('quantencomputer'),
          reason: 'die gesuchten Begriffe gehören in die Antwort — sonst rät '
              'der Nutzer, mit welchen anderen Worten er es versuchen soll');
    });

    test('ADVERSARIAL: Fundstellen ja, Antwort erfunden → verworfen', () async {
      // Das Modell behauptet eine Zahl, die in KEINEM Satz vorkommt — der
      // klassische Halluzinationsfall.
      final engine = _engine((_) => '{"aussagen":[{"text":"Das Quantum betraegt '
          '250 Millisekunden.","quellen":[4]}]}');

      final a = (await engine.ask(
        question: 'Wie lang ist das Quantum?',
        recording: _rec,
      ))
          .valueOrNull!;

      expect(a.outcome, ChatOutcome.notGrounded,
          reason: 'eine erfundene Zahl darf NIE als Antwort erscheinen');
      expect(a.claims, isEmpty);
      // Aber sie bleibt einsehbar — verwerfen heißt nicht verschweigen.
      expect(a.result.rejected, hasLength(1));
      expect(a.result.rejected.single.reason, RejectionReason.unsupportedFact);
      expect(a.result.rejected.single.offendingToken, '250');
    });

    test('ADVERSARIAL: erfundene Quellennummer → verworfen', () async {
      final engine = _engine((_) =>
          '{"aussagen":[{"text":"Der Scheduler nutzt Prioritaeten.","quellen":[99]}]}');

      final a = (await engine.ask(
        question: 'Wie arbeitet der Scheduler?',
        recording: _rec,
      ))
          .valueOrNull!;

      expect(a.outcome, ChatOutcome.notGrounded);
      expect(a.result.rejected.single.reason, RejectionReason.invalidReference);
    });

    test('ADVERSARIAL: Aussage ohne Deckung in den zitierten Sätzen → verworfen',
        () async {
      final engine = _engine((_) => '{"aussagen":[{"text":"Die Klausur wird '
          'muendlich abgehalten und dauert lange.","quellen":[1]}]}');

      final a = (await engine.ask(
        question: 'Wie laeuft die Klausur ab?',
        recording: _rec,
      ))
          .valueOrNull!;

      expect(a.outcome, ChatOutcome.notGrounded);
      expect(a.result.rejected.single.reason,
          RejectionReason.insufficientCoverage);
    });

    test('das Modell sagt selbst nichts (leere Liste) → kein Fehler', () async {
      // Von `chatGrammar` ausdrücklich erlaubt und im Prompt verlangt. Würde
      // das als Fehler gelten, hätte das Modell den Anreiz, etwas zu schreiben.
      final engine = _engine((_) => '{"aussagen":[]}');

      final ergebnis = await engine.ask(
        question: 'Wie arbeitet der Scheduler?',
        recording: _rec,
      );

      expect(ergebnis.isOk, isTrue, reason: 'Schweigen ist kein Defekt');
      expect(ergebnis.valueOrNull!.outcome, ChatOutcome.notGrounded);
    });

    test('unbrauchbare Modellausgabe ist ein FEHLER, kein „weiß nicht"',
        () async {
      final engine = _engine((_) => 'Ich bin ein Sprachmodell und denke laut.');

      final ergebnis = await engine.ask(
        question: 'Wie arbeitet der Scheduler?',
        recording: _rec,
      );

      expect(ergebnis.isErr, isTrue,
          reason: 'ein Defekt darf nicht als Aussage über den Inhalt '
              'durchgehen — sonst bleiben Fehler unsichtbar');
      expect(ergebnis.fold((_) => '', (e) => e.code), ErrorCodes.decodeFailed);
    });
  });

  group('Die beiden Neins sind unterscheidbar', () {
    test('noHits und notGrounded sind verschiedene Ausgänge', () async {
      final ohne = (await _engine((_) => '{"aussagen":[]}').ask(
        question: 'Was wurde über Quantenverschraenkung gesagt?',
        recording: _rec,
      ))
          .valueOrNull!;
      final mit = (await _engine((_) => '{"aussagen":[]}').ask(
        question: 'Wie arbeitet der Scheduler?',
        recording: _rec,
      ))
          .valueOrNull!;

      expect(ohne.outcome, ChatOutcome.noHits,
          reason: 'Fall 1: „such mit anderen Worten"');
      expect(mit.outcome, ChatOutcome.notGrounded,
          reason: 'Fall 2: „gibt es wirklich nicht"');
      expect(mit.passages, greaterThan(0),
          reason: 'im zweiten Fall gab es sehr wohl Material');
    });
  });

  group('Der Erfolgsfall', () {
    test('belegte Aussage kommt durch und trägt ihre Quellen', () async {
      final engine = _engine((_) => '{"aussagen":[{"text":"Threads teilen sich '
          'den Adressraum ihres Prozesses.","quellen":[3]}]}');

      final a = (await engine.ask(
        question: 'Was ist der Unterschied zwischen Prozess und Thread?',
        recording: _rec,
      ))
          .valueOrNull!;

      expect(a.outcome, ChatOutcome.answered);
      expect(a.claims, hasLength(1));
      final beleg = a.claims.single.sources.single;
      expect(beleg.text, contains('Adressraum'));
      // Der Beleg trägt den Rückverweis, aus dem der Klick-Sprung entsteht.
      expect(beleg.audioRef.segmentId.value, 's1');
      expect(beleg.audioRef.offsetMs, beleg.startMs);
    });

    test('Prompt nummeriert lückenlos ab 1 und enthält die Frage', () async {
      final runner = _ScriptedRunner((_) => '{"aussagen":[]}');
      final engine = GroundedChatEngine(
        retrieval: TranscriptRetrieval(transcripts: _FakeTranscripts(_transkript)),
        runner: runner,
      );

      await engine.ask(question: 'Wie arbeitet der Scheduler?', recording: _rec);

      final prompt = runner.prompts.single;
      expect(prompt, contains('FRAGE: Wie arbeitet der Scheduler?'));
      expect(prompt, contains('[1] '));
      expect(prompt, contains('gib keine Aussage an'),
          reason: 'der Prompt muss dem Modell ausdrücklich erlauben zu schweigen');
      expect(prompt, isNot(contains('{"aussagen"')),
          reason: 'ein JSON-Beispiel im Prompt kollidiert mit dem Parser — '
              'llama-cli gibt den Prompt mit aus (real passiert)');
      // Keine Satznummer über die Zahl der Fundstellen hinaus.
      final nummern = RegExp(r'^\[(\d+)\] ', multiLine: true)
          .allMatches(prompt)
          .map((m) => int.parse(m.group(1)!))
          .toList();
      expect(nummern, List.generate(nummern.length, (i) => i + 1),
          reason: 'lückenhafte Nummern hießen falsche Belege');
    });
  });

  group('Das Fenster der Wortdeckung MUSS beim Chat null sein', () {
    // Der subtilste Fallstrick des ganzen Features. In M6 zählen Nachbarsätze
    // zur Wortdeckung mit — dort liegt eine zusammenhängende Passage vor. Hier
    // ist die Satzliste eine Aneinanderreihung DISJUNKTER Fundstellen: Nachbar
    // in der Liste heißt NICHT Nachbar in der Aufnahme.
    //
    // Dieser Test stellt genau das her: Aussage zitiert eine Fundstelle, ihre
    // Wörter stammen aber aus der thematisch fremden Fundstelle daneben.

    final weitAuseinander = <TranscriptSentence>[
      _s(0, 'Der Scheduler entscheidet ueber die Reihenfolge der Threads.'),
      // ... dazwischen 40 Minuten Vorlesung ...
      _s(300, 'Die Klausur besteht aus Multiple Choice und Freitext.'),
    ];

    test('Wörter aus der NACHBAR-Fundstelle decken die Aussage nicht',
        () async {
      final engine = GroundedChatEngine(
        retrieval: TranscriptRetrieval(
          transcripts: _FakeTranscripts(weitAuseinander),
          neighboursBefore: 0,
          neighboursAfter: 0,
        ),
        // Zitiert wird Fundstelle 1 (Scheduler), der Wortlaut stammt aus
        // Fundstelle 2 (Klausur) — die in der Liste direkt daneben steht.
        runner: _ScriptedRunner((_) => '{"aussagen":[{"text":"Die Klausur '
            'besteht aus Multiple Choice und Freitext.","quellen":[1]}]}'),
      );

      final a = (await engine.ask(
        question: 'Was ist zur Klausur und zum Scheduler gesagt worden?',
        recording: _rec,
      ))
          .valueOrNull!;

      expect(a.passages, 2, reason: 'beide Fundstellen liegen im Prompt');
      expect(a.outcome, ChatOutcome.notGrounded,
          reason: 'mit einem Fenster von 1 wuerde die Aussage durchgehen, '
              'obwohl sie einen Satz aus einer voellig anderen Stelle der '
              'Aufnahme zitiert — genau die Hintertuer, gegen die das Tor '
              'gebaut ist');
      expect(a.result.rejected.single.reason,
          RejectionReason.insufficientCoverage);
    });
  });

  group('Grammatik', () {
    test('erlaubt die leere Liste, die Zusammenfassung nicht', () {
      expect(chatGrammar, contains('(claim ("," claim){0,3})?'));
      expect(claimGrammar, contains('claim ("," claim){0,7}'));
      expect(claimGrammar, isNot(contains(')?')),
          reason: 'bei der Zusammenfassung ist mindestens eine Aussage richtig');
    });

    test('parseChatClaims liest die leere Liste als gültiges Ergebnis', () {
      final p = parseChatClaims('{"aussagen":[]}');
      expect(p.failed, isFalse);
      expect(p.claims, isEmpty);
      // Dieselbe Eingabe gilt für die Zusammenfassung als Fehler.
      expect(parseClaimsResult('{"aussagen":[]}').failed, isTrue);
    });
  });
}
