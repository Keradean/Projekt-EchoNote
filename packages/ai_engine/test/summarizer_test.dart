/// M6(b)-ABNAHME: Chunking, globale Quellenverweise, Reduce durch dasselbe Tor.
library;

import 'package:echonote_ai_engine/echonote_ai_engine.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:test/test.dart';

TranscriptSentence _s(int i, String text, {bool uncertain = false}) =>
    TranscriptSentence(
      id: SentenceId('x$i'),
      recordingId: const RecordingId('r1'),
      segmentId: const SegmentId('s1'),
      text: text,
      startMs: i * 10000,
      endMs: i * 10000 + 5000,
      confidence: uncertain ? 0.3 : 0.95,
      audioRef: AudioRef(segmentId: const SegmentId('s1'), offsetMs: i * 10000),
      isUncertain: uncertain,
    );

/// Runner-Fake.
///
/// Unterscheidet bewusst nach **Prompt-Art** statt nach Aufrufposition: Wie viele
/// Abschnitte entstehen, hängt vom Chunker ab — ein positionsbasierter Fake würde
/// die Reduce-Ausgabe verschlucken, sobald sich die Zerlegung ändert, und der
/// Test prüfte dann etwas anderes als gedacht.
final class _ScriptedRunner implements LlamaRunner {
  _ScriptedRunner({this.chunkOutputs = const [], this.reduceOutput});

  final List<String> chunkOutputs;
  final String? reduceOutput;

  final prompts = <String>[];
  int calls = 0;
  int chunkCalls = 0;
  int reduceCalls = 0;

  bool _isReduce(String prompt) => prompt.contains('Verdichte');

  /// Die Grammatik erzwingt mindestens eine Aussage — eine leere Liste wäre eine
  /// Ausgabe, die es in Wirklichkeit nicht geben kann, und gilt inzwischen zu
  /// Recht als Fehlschlag. Der Fake muss das abbilden.
  static const _defaultOutput =
      '{"aussagen":[{"text":"Die Vorlesung behandelt ein Thema ausführlich und '
      'genau.","quellen":[1]}]}';

  @override
  Future<String> run({
    required String prompt,
    required String grammar,
    int maxTokens = 900,
  }) async {
    prompts.add(prompt);
    calls++;
    if (_isReduce(prompt)) {
      reduceCalls++;
      return reduceOutput ?? _defaultOutput;
    }
    final i = chunkCalls++;
    return i < chunkOutputs.length ? chunkOutputs[i] : _defaultOutput;
  }
}

String _json(List<(String, List<int>)> claims) {
  final parts = claims.map((c) =>
      '{"text":"${c.$1}","quellen":[${c.$2.join(',')}]}');
  return '{"aussagen":[${parts.join(',')}]}';
}

void main() {
  group('Chunking', () {
    test('kurzes Transkript ergibt genau einen Abschnitt', () {
      final chunks = const TranscriptChunker()
          .split([_s(1, 'Kurz.'), _s(2, 'Auch kurz.')]);
      expect(chunks, hasLength(1));
      expect(chunks.single.globalStartIndex, 0);
    });

    test('langes Transkript wird lückenlos und überschneidungsfrei geteilt', () {
      final sentences = [
        for (var i = 1; i <= 60; i++) _s(i, 'Satz $i mit etwas Text darin.'),
      ];
      final chunks = const TranscriptChunker(maxCharsPerChunk: 300).split(sentences);

      expect(chunks.length, greaterThan(1));
      // Jeder Satz kommt genau einmal vor, in der richtigen Reihenfolge.
      final rebuilt = [for (final c in chunks) ...c.sentences];
      expect(rebuilt.map((s) => s.id.value),
          sentences.map((s) => s.id.value).toList());
      // Die globalen Startindizes passen zur Zerlegung.
      var expected = 0;
      for (final c in chunks) {
        expect(c.globalStartIndex, expected);
        expected += c.sentences.length;
      }
    });

    test('leeres Transkript ergibt keine Abschnitte', () {
      expect(const TranscriptChunker().split([]), isEmpty);
    });
  });

  group('OFF-BY-CHUNK: Verweise zeigen auf GLOBALE Sätze', () {
    test('lokale Nummer 1 in Abschnitt 2 wird zur globalen Nummer 11', () {
      final chunk = TranscriptChunk(
        sentences: [for (var i = 11; i <= 20; i++) _s(i, 'Satz $i')],
        globalStartIndex: 10,
      );
      expect(chunk.toGlobalNumber(1), 11);
      expect(chunk.toGlobalNumber(10), 20);

      final mapped = mapClaimsToGlobal(
        const [RawClaim(text: 'Aussage', sourceNumbers: [1])],
        chunk,
      );
      expect(mapped.single.sourceNumbers, [11],
          reason: 'ohne Umrechnung wäre es Satz 1 — ein formal gültiger Beleg, '
              'der auf den falschen Satz zeigt');
    });

    test('der aufgelöste Quellsatz ist der RICHTIGE, nicht nur irgendeiner', () {
      // Der Kern des Tests: Ein fehlendes Mapping würde NICHT auffallen, wenn
      // man nur prüft, ob überhaupt eine Quelle gefunden wurde. Geprüft wird
      // deshalb die Identität des Satzes.
      final sentences = [
        for (var i = 1; i <= 20; i++) _s(i, 'Inhalt von Satz Nummer $i.'),
      ];
      final chunk = TranscriptChunk(
        sentences: sentences.sublist(10),
        globalStartIndex: 10,
      );
      final mapped = mapClaimsToGlobal(
        const [RawClaim(text: 'Inhalt von Satz Nummer 11.', sourceNumbers: [1])],
        chunk,
      );
      final verified = const GroundingGate()
          .verify(claims: mapped, sentences: sentences);

      expect(verified.accepted, hasLength(1));
      final source = verified.accepted.single.sources.single;
      expect(source.id.value, 'x11',
          reason: 'ohne Mapping wäre hier x1 — ebenfalls „gültig", aber falsch');
      expect(source.text, contains('Nummer 11'));
      expect(source.startMs, 110000);
    });

    test('Verweis außerhalb des Abschnitts wird verworfen, nicht umgerechnet', () {
      final chunk = TranscriptChunk(
        sentences: [for (var i = 11; i <= 15; i++) _s(i, 'Satz $i')],
        globalStartIndex: 10,
      );
      final mapped = mapClaimsToGlobal(
        const [RawClaim(text: 'Aussage', sourceNumbers: [1, 99])],
        chunk,
      );
      expect(mapped.single.sourceNumbers, [11],
          reason: '99 gab es im Abschnitt nicht — kein Beleg, kein Umrechnen');
    });

    test('Aussage ohne verwertbare Quelle scheitert regulär am Tor', () {
      final sentences = [for (var i = 1; i <= 5; i++) _s(i, 'Satz $i')];
      final chunk = TranscriptChunk(sentences: sentences, globalStartIndex: 0);
      final mapped = mapClaimsToGlobal(
        const [RawClaim(text: 'Aussage', sourceNumbers: [42])],
        chunk,
      );
      final verified = const GroundingGate()
          .verify(claims: mapped, sentences: sentences);
      expect(verified.accepted, isEmpty);
      expect(verified.rejected.single.reason, RejectionReason.invalidReference);
    });
  });

  group('Parsing der Modellausgabe', () {
    test('liest Aussagen samt Quellen aus verrauschter Ausgabe', () {
      final claims = parseClaims(
        'Banner-Zeug\n> Prompt-Echo\n${_json([('Eine Aussage.', [1, 2])])}\n[ 10 t/s ]',
      );
      expect(claims, hasLength(1));
      expect(claims.single.text, 'Eine Aussage.');
      expect(claims.single.sourceNumbers, [1, 2]);
    });

    test('entfernt Quellenverweise, die im Aussagetext gelandet sind', () {
      // Genau die Form, die echte 7B-Ausgabe erzeugt hat und die im Real-Lauf
      // die Hälfte der Aussagen zu Unrecht scheitern ließ.
      expect(
        stripReferenceArtifacts(
            'Beide sind Spätantike, nicht Renaissance (Sätze 4, 6, 7, 8).'),
        'Beide sind Spätantike, nicht Renaissance.',
      );
      expect(stripReferenceArtifacts('Die Grenzen sind künstlich (Satz 42).'),
          'Die Grenzen sind künstlich.');
      expect(stripReferenceArtifacts('Aussage (Quellen: 12, 13)'), 'Aussage');
      expect(stripReferenceArtifacts('Aussage [Sätze 1, 2]'), 'Aussage');
    });

    test('lässt ECHTE Zahlen unangetastet — sie bleiben prüfpflichtig', () {
      // Die Bereinigung darf keine Hintertür für erfundene Fakten öffnen.
      const withFacts =
          'Die Klausur ist am 15. Mai um 10 Uhr, das Quantum 20 Millisekunden.';
      expect(stripReferenceArtifacts(withFacts), withFacts);
      expect(stripReferenceArtifacts('Er nannte drei Punkte (siehe oben).'),
          'Er nannte drei Punkte (siehe oben).');
    });

    test('bereinigte Aussage passiert die Fakten-Sperre wieder', () {
      final sentences = [
        _s(1, 'Beide sind Spätantike und nicht Renaissance einzuordnen.'),
      ];
      final claims = parseClaims(_json([
        ('Beide sind Spätantike, nicht Renaissance (Sätze 4, 6).', [1]),
      ]));
      final r = const GroundingGate()
          .verify(claims: claims, sentences: sentences);
      expect(r.accepted, hasLength(1),
          reason: 'die Ziffern 4 und 6 waren ein Formatierungsartefakt, '
              'keine Tatsachenbehauptung');
    });

    test('REGRESSION: rohe Zeilenumbrüche im Textfeld kosten keinen Abschnitt',
        () {
      // Echte 7B-Ausgabe enthielt mehrzeilige Textfelder. Rohe Umbrüche sind in
      // JSON-Strings ungültig — ohne Entschärfung lieferte der komplette
      // Abschnitt stillschweigend null Aussagen.
      const broken = '{"aussagen":[{"text":"\nErste Aussage.\n","quellen":[1]},'
          '{"text":"\nZweite Aussage.\n","quellen":[2]}]}';
      final claims = parseClaims(broken);
      expect(claims, hasLength(2));
      expect(claims.first.text, 'Erste Aussage.');
      expect(claims.last.sourceNumbers, [2]);
    });

    test('Grammatik verbietet Steuerzeichen im Textfeld', () {
      expect(claimGrammar, contains(r'\n'),
          reason: 'text-Regel muss Zeilenumbrüche ausschließen');
    });

    test('Grammatik deckelt die Aussagenzahl strukturell', () {
      // Ohne Obergrenze lief das Modell in eine Wiederholungsschleife (74
      // Aussagen aus 44 Sätzen). Die Grenze ist Absicht, kein Versehen.
      expect(claimGrammar, contains('{0,7}'),
          reason: 'höchstens acht Aussagen je Lauf');
      expect(claimGrammar, isNot(contains('claim)*')),
          reason: 'unbegrenzte Wiederholung wäre die Schleife');
    });

    test('unbrauchbare Ausgabe ergibt keine Aussagen statt Rateversuche', () {
      expect(parseClaims('völlig kaputt'), isEmpty);
      expect(parseClaims('{"aussagen": nicht-json}'), isEmpty);
      expect(parseClaims(''), isEmpty);
    });
  });

  group('REDUCE läuft durch dasselbe Tor', () {
    final sentences = [
      for (var i = 1; i <= 40; i++)
        _s(i, 'Die Vorlesung behandelt Thema $i ausführlich und genau.'),
    ];

    test('mehrere Abschnitte lösen einen Reduce-Schritt aus', () async {
      final runner = _ScriptedRunner(
        chunkOutputs: [
          _json([('Die Vorlesung behandelt Thema 1 ausführlich.', [1])]),
          _json([('Die Vorlesung behandelt Thema 21 ausführlich.', [1])]),
        ],
        reduceOutput:
            _json([('Die Vorlesung behandelt Thema 1 ausführlich.', [1])]),
      );
      final run = await GroundedSummarizer(
        runner: runner,
        chunker: const TranscriptChunker(maxCharsPerChunk: 700),
      ).summarize(sentences);

      expect(run.chunkCount, greaterThan(1));
      expect(runner.chunkCalls, run.chunkCount,
          reason: 'je Abschnitt genau ein Lauf');
      expect(runner.reduceCalls, 1, reason: 'genau ein Verdichtungslauf');
      expect(run.result.summaryRejected, isFalse);
    });

    test('ERFUNDENES aus dem Reduce-Schritt wird verworfen', () async {
      // Die Naht: Der Reduce erzeugt neue Aussagen. Schmuggelt er einen
      // erfundenen Fakt ein, muss das zweite Tor ihn abfangen.
      final runner = _ScriptedRunner(
        chunkOutputs: [
          // Zitiert bewusst lokal [1] und ist in jedem Abschnitt gedeckt —
          // der Test soll den Reduce prüfen, nicht die Chunk-Grenzen.
          _json([('Die Vorlesung behandelt ein Thema ausführlich und genau.', [1])]),
          _json([('Die Vorlesung behandelt ein Thema ausführlich und genau.', [1])]),
        ],
        // Verdichtung mit eingeschmuggeltem, nirgends belegtem Datum:
        reduceOutput: _json([
          ('Die Vorlesung behandelt ein Thema ausführlich und genau.', [1]),
          ('Die Klausur findet am 15. Dezember statt.', [1]),
        ]),
      );
      final run = await GroundedSummarizer(
        runner: runner,
        chunker: const TranscriptChunker(maxCharsPerChunk: 700),
      ).summarize(sentences);

      expect(run.reduceRejected, greaterThan(0),
          reason: 'ohne zweite Prüfung wäre der Reduce die Hintertür');
      expect(
        run.result.accepted.map((c) => c.text),
        isNot(contains(contains('Dezember'))),
        reason: 'die erfundene Aussage darf nicht im Ergebnis stehen',
      );
    });

    test('leerer Reduce fällt auf die geprüften Abschnitts-Aussagen zurück',
        () async {
      final runner = _ScriptedRunner(
        chunkOutputs: [
          _json([('Die Vorlesung behandelt ein Thema ausführlich und genau.', [1])]),
          _json([('Die Vorlesung behandelt ein Thema ausführlich und genau.', [1])]),
        ],
        reduceOutput: 'kaputte Ausgabe',
      );
      final run = await GroundedSummarizer(
        runner: runner,
        chunker: const TranscriptChunker(maxCharsPerChunk: 700),
      ).summarize(sentences);

      expect(run.result.accepted, hasLength(run.mapAccepted),
          reason: 'belegt und ungefiltert ist besser als leer');
      expect(run.usedMapFallback, isTrue);
    });

    test('einzelner Abschnitt braucht keinen Reduce-Lauf', () async {
      final runner = _ScriptedRunner(chunkOutputs: [
        _json([('Die Vorlesung behandelt Thema 1 ausführlich.', [1])]),
      ]);
      final run = await GroundedSummarizer(runner: runner)
          .summarize(sentences.take(3).toList());

      expect(run.chunkCount, 1);
      expect(runner.reduceCalls, 0, reason: 'kein zweiter Modelllauf ohne Not');
      expect(run.reduceRejected, 0);
    });
  });

  group('STILLER VERLUST: unbrauchbare Abschnitts-Ausgabe fällt auf', () {
    final sentences = [
      for (var i = 1; i <= 40; i++)
        _s(i, 'Die Vorlesung behandelt Thema $i ausführlich und genau.'),
    ];

    test('abgeschnittene Ausgabe wird als Fehler erkannt, nicht als "leer"', () {
      // Die Grammatik erzwingt >= 1 Aussage — eine leere Liste kann daher keine
      // ehrliche Antwort sein, sondern nur ein verlorenes Ergebnis.
      final r = parseClaimsResult(
          '{"aussagen":[{"text":"Angefangene Aussage","quellen":[1');
      expect(r.failed, isTrue);
      expect(r.claims, isEmpty);
    });

    test('abgeschnittene Ausgabe rettet die vollständigen Aussagen — und '
        'bleibt trotzdem als unvollständig markiert', () {
      // Beobachtet an echter 7B-Ausgabe: 6478 Zeichen JSON, das schließende
      // "]}" fehlte. Alle Aussagen zu verwerfen hieße, 44 Sätze der Aufnahme
      // zu verlieren, obwohl fast alles vorlag.
      final r = parseClaimsResult(
        '{"aussagen":[{"text":"Erste vollständige Aussage.","quellen":[1]},'
        '{"text":"Zweite vollständige Aussage.","quellen":[2,3]},'
        '{"text":"Dritte, abgeschnittene Aus',
      );
      expect(r.claims, hasLength(2), reason: 'die vollständigen sind gerettet');
      expect(r.claims.first.text, 'Erste vollständige Aussage.');
      expect(r.claims.last.sourceNumbers, [2, 3]);
      expect(r.failed, isTrue,
          reason: 'Rettung macht den Abschnitt nicht vollständig');
      expect(r.failureReason, contains('abgeschnitten'));
    });

    test('halbe Aussagen werden NICHT ergänzt oder erraten', () {
      final r = parseClaimsResult(
          '{"aussagen":[{"text":"Nur der Anfang einer Aussage ohne Quellen');
      expect(r.claims, isEmpty);
      expect(r.failed, isTrue);
    });

    test('fehlende JSON-Ausgabe wird unterschieden', () {
      final r = parseClaimsResult('Das Modell hat nur Prosa geliefert.');
      expect(r.failed, isTrue);
      expect(r.failureReason, contains('keine JSON-Ausgabe'));
    });

    test('gültige Ausgabe gilt nicht als Fehler', () {
      final r = parseClaimsResult(_json([('Eine Aussage.', [1])]));
      expect(r.failed, isFalse);
      expect(r.claims, hasLength(1));
    });

    test('verlorener Abschnitt erscheint in der Bilanz und markiert die '
        'Zusammenfassung als unvollständig', () async {
      final runner = _ScriptedRunner(
        chunkOutputs: [
          _json([('Die Vorlesung behandelt ein Thema ausführlich und genau.', [1])]),
          '{"aussagen":[{"text":"abgeschnitten","quellen":[1', // kaputt
        ],
        reduceOutput:
            _json([('Die Vorlesung behandelt ein Thema ausführlich und genau.', [1])]),
      );
      final run = await GroundedSummarizer(
        runner: runner,
        chunker: const TranscriptChunker(maxCharsPerChunk: 700),
      ).summarize(sentences);

      expect(run.failedChunks, isNotEmpty,
          reason: 'der Abschnitt darf nicht spurlos verschwinden');
      expect(run.isIncomplete, isTrue,
          reason: '„alles Belegte" bliebe wahr, „das ist die Vorlesung" nicht');
      expect(run.failedChunks.first.failureReason, contains('abgeschnitten'));
      // Der verlorene Abschnitt zählt NICHT als 0 angenommene Aussagen mit,
      // sondern ist als unverarbeitet gekennzeichnet.
      expect(run.failedChunks.first.processed, isFalse);

      // Und er kommt in der Form heraus, die die Oberfläche anzeigt — sonst
      // endete die Erkennung im Datenmodell und der stille Verlust wäre nur
      // vom Parser in die Anzeige verschoben.
      final gaps = run.unprocessedSections;
      expect(gaps, hasLength(1));
      expect(gaps.first.firstSentenceNumber,
          run.failedChunks.first.globalFirstNumber);
      expect(gaps.first.lastSentenceNumber,
          run.failedChunks.first.globalLastNumber);
      expect(gaps.first.firstSentenceNumber, greaterThan(1),
          reason: 'die Lücke muss auf GLOBALE Satznummern zeigen, sonst weist '
              'der Hinweis den Nutzer auf die falsche Stelle im Transkript');
      expect(gaps.first.reason, contains('abgeschnitten'));
    });

    test('ohne Fehlschläge ist die Zusammenfassung vollständig', () async {
      final runner = _ScriptedRunner(
        chunkOutputs: [
          _json([('Die Vorlesung behandelt ein Thema ausführlich und genau.', [1])]),
          _json([('Die Vorlesung behandelt ein Thema ausführlich und genau.', [1])]),
        ],
        reduceOutput:
            _json([('Die Vorlesung behandelt ein Thema ausführlich und genau.', [1])]),
      );
      final run = await GroundedSummarizer(
        runner: runner,
        chunker: const TranscriptChunker(maxCharsPerChunk: 700),
      ).summarize(sentences);
      expect(run.isIncomplete, isFalse);
      expect(run.failedChunks, isEmpty);
      expect(run.unprocessedSections, isEmpty);
    });
  });

  group('Kennzahlen und Randfälle', () {
    test('leeres Transkript liefert leeres, nicht abgelehntes Ergebnis', () async {
      final run = await GroundedSummarizer(runner: _ScriptedRunner())
          .summarize(const []);
      expect(run.chunkCount, 0);
      expect(run.result.accepted, isEmpty);
      expect(run.result.summaryRejected, isFalse);
    });

    test('nichts Belegbares führt zur Ablehnung der Zusammenfassung', () async {
      final runner = _ScriptedRunner(chunkOutputs: [
        _json([('Erfunden am 9. September um 3 Uhr.', [1])]),
      ]);
      final run = await GroundedSummarizer(runner: runner)
          .summarize([_s(1, 'Ein harmloser Satz ohne Zahlen.')]);
      expect(run.result.accepted, isEmpty);
      expect(run.result.summaryRejected, isTrue);
      expect(run.mapRejected, 1);
    });

    test('Unsicherheit aus dem Transkript wird bis ins Ergebnis vererbt',
        () async {
      final runner = _ScriptedRunner(chunkOutputs: [
        _json([('Der Kontextwechsel kostet Zeit.', [1])]),
      ]);
      final run = await GroundedSummarizer(runner: runner)
          .summarize([_s(1, 'Der Kontextwechsel kostet Zeit.', uncertain: true)]);
      expect(run.result.accepted.single.isUncertain, isTrue);
    });
  });
}
