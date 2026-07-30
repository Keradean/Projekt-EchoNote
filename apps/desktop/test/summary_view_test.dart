/// M6(a): Die Oberfläche darf nicht mehr Sicherheit versprechen als das Tor liefert.
library;

import 'package:echonote/summary_view.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TranscriptSentence _s(int i, String text, {bool uncertain = false}) =>
    TranscriptSentence(
      id: SentenceId('x$i'),
      recordingId: const RecordingId('r1'),
      segmentId: const SegmentId('s1'),
      text: text,
      startMs: i * 10000,
      endMs: i * 10000 + 4000,
      confidence: uncertain ? 0.3 : 0.95,
      audioRef: AudioRef(segmentId: const SegmentId('s1'), offsetMs: i * 10000),
      isUncertain: uncertain,
    );

Future<void> _pump(
  WidgetTester tester,
  GroundingResult result, {
  void Function(TranscriptSentence)? onJump,
  List<UnprocessedSection> gaps = const [],
}) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SummaryView(
          result: result,
          unprocessedSections: gaps,
          onJumpToSource: onJump ?? (_) {},
        ),
      ),
    ));

GroundingResult _oneClaim() => GroundingResult(
      accepted: [
        GroundedClaim(
          text: 'Ein Prozess ist ein Programm in Ausführung.',
          sources: [_s(1, 'Ein Prozess ist ein Programm in Ausführung.')],
          isUncertain: false,
        ),
      ],
      rejected: const [],
      summaryRejected: false,
    );

void main() {
  testWidgets('Der Hinweis auf die Prüftiefe ist IMMER sichtbar', (tester) async {
    await _pump(
      tester,
      GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Ein Prozess ist ein Programm in Ausführung.',
            sources: [_s(1, 'Ein Prozess ist ein Programm in Ausführung.')],
            isUncertain: false,
          ),
        ],
        rejected: const [],
        summaryRejected: false,
      ),
    );

    final disclosure = find.byKey(const Key('grounding-disclosure'));
    expect(disclosure, findsOneWidget);
    final text = tester.widget<Text>(disclosure).data!;
    expect(text, contains('Wortlaut'));
    expect(text, contains('Sinn'),
        reason: 'die Negations-Lücke muss im Produkt benannt sein, nicht nur '
            'in der Architekturdoku');
  });

  testWidgets('Belegte Aussage zeigt anklickbare Quellen mit Zeitstempel',
      (tester) async {
    TranscriptSentence? jumped;
    await _pump(
      tester,
      GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Round Robin nutzt ein Zeitquantum.',
            sources: [_s(2, 'Round Robin nutzt ein festes Zeitquantum.')],
            isUncertain: false,
          ),
        ],
        rejected: const [],
        summaryRejected: false,
      ),
      onJump: (s) => jumped = s,
    );

    expect(find.text('00:00:20'), findsOneWidget);
    await tester.tap(find.byKey(const Key('source-x2')));
    await tester.pump();
    expect(jumped?.id.value, 'x2', reason: 'Beleg führt zurück zur Audiostelle');
  });

  testWidgets('Aussage auf unsicherer Passage ist als solche gekennzeichnet',
      (tester) async {
    await _pump(
      tester,
      GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Der Kontextwechsel kostet Zeit.',
            sources: [_s(5, 'Der Kontextwechsel kostet Zeit.', uncertain: true)],
            isUncertain: true,
          ),
        ],
        rejected: const [],
        summaryRejected: false,
      ),
    );
    expect(find.textContaining('unsicher erkannte Passage'), findsOneWidget);
  });

  testWidgets('Verworfene Aussagen werden gezählt und bleiben einsehbar',
      (tester) async {
    await _pump(
      tester,
      GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Belegte Aussage.',
            sources: [_s(1, 'Belegte Aussage.')],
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
    );

    expect(find.textContaining('1 Aussage wurde verworfen'), findsOneWidget);
    // Aufklappen zeigt Text UND Grund — Verwerfen ist nicht heimlich.
    await tester.tap(find.byKey(const Key('discarded-claims')));
    await tester.pumpAndSettle();
    expect(find.text('Die Klausur ist am 22. Mai.'), findsOneWidget);
    expect(find.textContaining('„22"'), findsOneWidget);
  });

  testWidgets('Abgelehnte Zusammenfassung zeigt KEINE Restaussagen',
      (tester) async {
    await _pump(
      tester,
      GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Diese eine Aussage war belegt.',
            sources: [_s(1, 'Diese eine Aussage war belegt.')],
            isUncertain: false,
          ),
        ],
        rejected: const [
          RejectedClaim(text: 'Erfunden A.', reason: RejectionReason.unsupportedFact),
          RejectedClaim(text: 'Erfunden B.', reason: RejectionReason.unsupportedFact),
        ],
        summaryRejected: true,
      ),
    );

    expect(find.byKey(const Key('summary-rejected')), findsOneWidget);
    expect(find.text('Diese eine Aussage war belegt.'), findsNothing,
        reason: 'ein gefiltertes Restartefakt sähe vollständig aus — deshalb '
            'wird gar nichts davon angezeigt');
    expect(find.textContaining('67 %'), findsOneWidget);
  });

  // =========================================================================
  // M6(d): Der stille Verlust darf nicht vom Parser in die Anzeige wandern
  // =========================================================================

  testWidgets('FEHLSTELLE: unverarbeiteter Abschnitt ist im UI sichtbar '
      'und benennt die betroffenen Sätze', (tester) async {
    await _pump(
      tester,
      _oneClaim(),
      gaps: const [
        UnprocessedSection(
          firstSentenceNumber: 41,
          lastSentenceNumber: 84,
          reason: 'Ausgabe abgeschnitten',
        ),
      ],
    );

    final banner = find.byKey(const Key('summary-incomplete'));
    expect(banner, findsOneWidget,
        reason: 'eine Zusammenfassung, der ein Abschnitt fehlt, sieht '
            'vollständig aus — nur der Hinweis verhindert, dass sie als '
            'vollständig gelesen wird');
    expect(find.textContaining('Unvollständig'), findsOneWidget);
    expect(find.textContaining('Satz 41–84'), findsOneWidget,
        reason: 'der Nutzer muss nachlesen können, WAS fehlt, nicht nur DASS '
            'etwas fehlt');

    // Der Hinweis wiegt so schwer wie die Unsicherheits-Markierung in M4:
    // Warnfläche, nicht dezenter Grauton.
    final scheme = Theme.of(tester.element(banner)).colorScheme;
    expect(tester.widget<Container>(banner).color, scheme.errorContainer);
  });

  testWidgets('vollständige Zusammenfassung zeigt KEINEN Fehlstellen-Hinweis',
      (tester) async {
    await _pump(tester, _oneClaim());
    expect(find.byKey(const Key('summary-incomplete')), findsNothing,
        reason: 'sonst wäre die Warnung Dauerzustand und damit bedeutungslos');
    expect(find.byKey(const Key('grounding-disclosure')), findsOneWidget);
  });

  testWidgets('Fehlstellen-Hinweis verdrängt die Aussagen nicht', (tester) async {
    await _pump(
      tester,
      _oneClaim(),
      gaps: const [
        UnprocessedSection(
          firstSentenceNumber: 5,
          lastSentenceNumber: 9,
          reason: 'Ausgabe unbrauchbar',
        ),
      ],
    );
    expect(find.text('Ein Prozess ist ein Programm in Ausführung.'),
        findsOneWidget);
    expect(find.byKey(const Key('source-x1')), findsOneWidget,
        reason: 'die belegten Aussagen bleiben vollständig bedienbar');
    expect(find.byKey(const Key('grounding-disclosure')), findsOneWidget);
  });
}
