/// M6(a)-ABNAHME: das Grounding-Tor.
///
/// Fixtures sind echte deutsche Vorlesungssätze. Der Kern ist die **adversariale
/// Injektion**: eine erfundene Aussage wird eingeschleust und muss nachweislich
/// verworfen werden. Ein Tor, das nicht beweisbar verwirft, ist ein Test, der
/// nicht fehlschlagen kann.
library;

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

/// Transkript wie aus einer echten Vorlesung (Nummerierung 1-basiert).
final _transcript = <TranscriptSentence>[
  _s(1, 'Ein Prozess ist ein Programm in Ausführung.'),
  _s(2, 'Round Robin nutzt ein festes Zeitquantum von 20 Millisekunden.'),
  _s(3, 'Die Klausur findet am 15. Mai um 10 Uhr in Hörsaal B statt.'),
  _s(4, 'Das Übungsblatt gebe ich vielleicht nächste Woche aus, '
      'das Datum reiche ich nach.'),
  _s(5, 'Der Kontextwechsel kostet Zeit.', uncertain: true),
];

void main() {
  const gate = GroundingGate();

  GroundingResult verify(List<RawClaim> claims) =>
      gate.verify(claims: claims, sentences: _transcript);

  group('Belegte Aussagen werden angenommen', () {
    test('wörtlich gedeckte Aussage passiert das Tor', () {
      final r = verify([
        const RawClaim(
          text: 'Ein Prozess ist ein Programm in Ausführung.',
          sourceNumbers: [1],
        ),
      ]);
      expect(r.accepted, hasLength(1));
      expect(r.rejected, isEmpty);
      expect(r.summaryRejected, isFalse);
    });

    test('Aussage trägt Quellsätze mit Zeitstempel für den Sprung', () {
      final r = verify([
        const RawClaim(
          text: 'Round Robin nutzt ein Zeitquantum von 20 Millisekunden.',
          sourceNumbers: [2],
        ),
      ]);
      final claim = r.accepted.single;
      expect(claim.sources.single.id.value, 'x2');
      expect(claim.sources.single.audioRef.segmentId.value, 's1');
      expect(claim.startMs, 20000);
    });

    test('umformulierte Aussage mit ausreichender Deckung passiert', () {
      final r = verify([
        const RawClaim(
          text: 'Die Klausur ist am 15. Mai in Hörsaal B.',
          sourceNumbers: [3],
        ),
      ]);
      expect(r.accepted, hasLength(1));
    });

    test('ausgeschriebenes Zahlwort in der Quelle deckt die Ziffer', () {
      // Whisper schreibt Zahlen mal als Ziffer, mal als Wort.
      final r = gate.verify(
        claims: const [
          RawClaim(text: 'Das Quantum beträgt 20 Millisekunden.', sourceNumbers: [1]),
        ],
        sentences: [_s(1, 'Das Zeitquantum beträgt zwanzig Millisekunden.')],
      );
      expect(r.accepted, hasLength(1),
          reason: '„zwanzig" in der Quelle muss die Ziffer 20 decken');
    });
  });

  group('ADVERSARIALE INJEKTION — das Tor muss verwerfen', () {
    test('erfundenes Datum wird verworfen (der Spike-A-Fehler)', () {
      // Genau die Halluzination, an der das 3B in Spike A scheiterte:
      // ein konkretes Datum, das nirgends gesagt wurde.
      final r = verify([
        const RawClaim(
          text: 'Das Übungsblatt muss am 22. Mai abgegeben werden.',
          sourceNumbers: [4],
        ),
      ]);
      expect(r.accepted, isEmpty, reason: 'darf NICHT durchkommen');
      expect(r.rejected.single.reason, RejectionReason.unsupportedFact);
      expect(r.rejected.single.offendingToken, '22');
    });

    test('erfundene Uhrzeit wird verworfen', () {
      final r = verify([
        const RawClaim(
          text: 'Die Klausur beginnt um 14 Uhr.',
          sourceNumbers: [3],
        ),
      ]);
      expect(r.accepted, isEmpty);
      expect(r.rejected.single.reason, RejectionReason.unsupportedFact);
      expect(r.rejected.single.offendingToken, '14');
    });

    test('erfundener Monat wird verworfen', () {
      final r = verify([
        const RawClaim(
          text: 'Die Klausur findet im April statt.',
          sourceNumbers: [3],
        ),
      ]);
      expect(r.accepted, isEmpty);
      expect(r.rejected.single.offendingToken, 'april');
    });

    test('Verweis auf einen nicht existierenden Satz wird verworfen', () {
      final r = verify([
        const RawClaim(text: 'Frei erfundene Aussage.', sourceNumbers: [99]),
      ]);
      expect(r.rejected.single.reason, RejectionReason.invalidReference);
    });

    test('Aussage ohne Quellenangabe wird verworfen', () {
      final r = verify([
        const RawClaim(text: 'Behauptung ohne Beleg.', sourceNumbers: []),
      ]);
      expect(r.rejected.single.reason, RejectionReason.invalidReference);
    });

    test('inhaltsfremde Aussage mit gültigem Verweis wird verworfen', () {
      // Der gefährliche Fall: die Quelle existiert, trägt die Aussage aber nicht.
      final r = verify([
        const RawClaim(
          text: 'Die Speicherverwaltung verwendet Paging und Segmentierung.',
          sourceNumbers: [1],
        ),
      ]);
      expect(r.accepted, isEmpty);
      expect(r.rejected.single.reason, RejectionReason.insufficientCoverage);
    });

    test('Injektion in eine sonst saubere Ausgabe trifft nur die Injektion', () {
      final r = verify([
        const RawClaim(
          text: 'Ein Prozess ist ein Programm in Ausführung.',
          sourceNumbers: [1],
        ),
        const RawClaim(
          text: 'Die Klausur findet am 3. April um 9 Uhr statt.', // erfunden
          sourceNumbers: [3],
        ),
        const RawClaim(
          text: 'Der Kontextwechsel kostet Zeit.',
          sourceNumbers: [5],
        ),
      ]);
      expect(r.accepted, hasLength(2));
      expect(r.rejected, hasLength(1));
      expect(r.rejected.single.text, contains('3. April'));
      expect(r.accepted.map((c) => c.text),
          isNot(contains(contains('April'))));
    });
  });

  group('Deckungsfenster gilt NUR für 3b, nie für die Fakten-Sperre', () {
    final transcript = <TranscriptSentence>[
      _s(1, 'Thomas von Aquin wird häufig genannt.'),
      _s(2, 'Er übernahm vieles von muslimischen Denkern.'),
      _s(3, 'Die Klausur findet am 15. Mai statt.'),
    ];

    test('Wortdeckung darf das Umfeld heranziehen', () {
      // Zitiert nur Satz 1, greift aber Wörter aus Satz 2 auf — typisch für
      // gesprochene Sprache, in der sich ein Gedanke über Sätze verteilt.
      final r = const GroundingGate(coverageWindow: 1).verify(
        claims: const [
          RawClaim(
            text: 'Thomas von Aquin übernahm vieles von muslimischen Denkern.',
            sourceNumbers: [1],
          ),
        ],
        sentences: transcript,
      );
      expect(r.accepted, hasLength(1));
    });

    test('ohne Fenster scheitert dieselbe Aussage an der Deckung', () {
      final r = const GroundingGate(coverageWindow: 0).verify(
        claims: const [
          RawClaim(
            text: 'Thomas von Aquin übernahm vieles von muslimischen Denkern.',
            sourceNumbers: [1],
          ),
        ],
        sentences: transcript,
      );
      expect(r.accepted, isEmpty,
          reason: 'belegt, dass das Fenster tatsächlich wirkt');
    });

    test('HINTERTÜR ZU: Zahl aus dem Nachbarsatz gilt NICHT als belegt', () {
      // Der gefährliche Fall: „15. Mai" steht in Satz 3, zitiert wird Satz 2.
      // Würde das Fenster auch für 3a gelten, käme diese Aussage durch.
      final r = const GroundingGate(coverageWindow: 1).verify(
        claims: const [
          RawClaim(
            text: 'Er übernahm vieles von Denkern am 15. Mai.',
            sourceNumbers: [2],
          ),
        ],
        sentences: transcript,
      );
      expect(r.accepted, isEmpty);
      expect(r.rejected.single.reason, RejectionReason.unsupportedFact);
      expect(r.rejected.single.offendingToken, '15',
          reason: 'die Fakten-Sperre prüft ausschließlich die ZITIERTEN Sätze');
    });
  });

  group('Unsicherheit wird vererbt, nicht verschluckt', () {
    test('Aussage auf unsicherem Satz bleibt — als unsicher markiert', () {
      final r = verify([
        const RawClaim(
          text: 'Der Kontextwechsel kostet Zeit.',
          sourceNumbers: [5],
        ),
      ]);
      expect(r.accepted, hasLength(1),
          reason: 'der Beleg existiert — er ist nur unzuverlässig');
      expect(r.accepted.single.isUncertain, isTrue);
    });

    test('gemischte Quellen: eine unsichere genügt für die Markierung', () {
      final r = verify([
        const RawClaim(
          text: 'Ein Prozess ist ein Programm; der Kontextwechsel kostet Zeit.',
          sourceNumbers: [1, 5],
        ),
      ]);
      expect(r.accepted.single.isUncertain, isTrue);
    });
  });

  group('Ablehnung der gesamten Zusammenfassung', () {
    test('Quote über 30 Prozent verwirft die Zusammenfassung als Ganzes', () {
      final r = verify([
        const RawClaim(text: 'Ein Prozess ist ein Programm in Ausführung.',
            sourceNumbers: [1]),
        const RawClaim(text: 'Die Klausur ist am 22. Juni.', sourceNumbers: [3]),
        const RawClaim(text: 'Es sind 99 Millisekunden.', sourceNumbers: [2]),
      ]);
      expect(r.rejectionRate, greaterThan(0.3));
      expect(r.summaryRejected, isTrue,
          reason: 'ein stark gefiltertes Restartefakt sähe vollständig aus');
    });

    test('Quote unter der Schwelle liefert eine gültige Zusammenfassung', () {
      final r = verify([
        const RawClaim(text: 'Ein Prozess ist ein Programm in Ausführung.',
            sourceNumbers: [1]),
        const RawClaim(text: 'Round Robin nutzt 20 Millisekunden Zeitquantum.',
            sourceNumbers: [2]),
        const RawClaim(text: 'Die Klausur ist am 15. Mai in Hörsaal B.',
            sourceNumbers: [3]),
        const RawClaim(text: 'Erfunden am 30. Juli.', sourceNumbers: [4]),
      ]);
      expect(r.rejectionRate, lessThanOrEqualTo(0.3));
      expect(r.summaryRejected, isFalse);
      expect(r.accepted, hasLength(3));
    });

    test('nichts Belegtes übrig gilt ebenfalls als abgelehnt', () {
      final r = verify([
        const RawClaim(text: 'Alles erfunden am 9. September.', sourceNumbers: [1]),
      ]);
      expect(r.accepted, isEmpty);
      expect(r.summaryRejected, isTrue);
    });

    test('Verwerfen ist nicht heimlich: verworfene Aussagen bleiben einsehbar', () {
      final r = verify([
        const RawClaim(text: 'Die Klausur ist am 22. Juni.', sourceNumbers: [3]),
      ]);
      expect(r.rejected.single.text, 'Die Klausur ist am 22. Juni.');
      expect(r.rejected.single.reason, isNotNull);
      expect(r.total, 1);
    });
  });

  group('Offenlegung der Prüftiefe', () {
    test('das Ergebnis trägt den Hinweis auf die Wortlaut-Prüfung', () {
      final r = verify(const []);
      expect(r.disclosure, contains('Wortlaut'));
      expect(r.disclosure, contains('Sinn'));
    });

    test('DOKUMENTIERTE GRENZE: eingefügtes „nicht" passiert die Prüfung', () {
      // Ehrlicher Negativtest — er hält die bekannte Lücke sichtbar, statt sie
      // zu verschweigen. Genau deshalb steht der Hinweis auch im Produkt.
      final r = verify([
        const RawClaim(
          text: 'Ein Prozess ist kein Programm in Ausführung.',
          sourceNumbers: [1],
        ),
      ]);
      expect(r.accepted, hasLength(1),
          reason: 'Wortdeckung ist keine Sinnprüfung — bekannte v1-Grenze, '
              'im Produkt offengelegt, NLI-Prüfung ist v2');
    });
  });
}
