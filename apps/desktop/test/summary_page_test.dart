/// M6(d): Die Kopplung Lauf → Seite → Anzeige.
///
/// Der Widget-Test der `SummaryView` allein genügt nicht: Er beweist nur, dass
/// die Ansicht einen Hinweis zeigen **kann**, wenn man ihr die Fehlstellen
/// übergibt. Ob die Seite sie überhaupt weiterreicht, ist die Stelle, an der
/// der stille Verlust erneut entstehen könnte — diesmal zwischen Datenmodell
/// und Oberfläche. Genau das prüft dieser Test.
library;

import 'package:echonote/di.dart';
import 'package:echonote/summary_view.dart';
import 'package:echonote/transcript_page.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _recording = RecordingId('r1');

TranscriptSentence _s(int i) => TranscriptSentence(
      id: SentenceId('x$i'),
      recordingId: _recording,
      segmentId: const SegmentId('s1'),
      text: 'Die Vorlesung behandelt Thema $i ausführlich und genau.',
      startMs: i * 6000,
      endMs: i * 6000 + 5000,
      confidence: 0.9,
      audioRef: AudioRef(segmentId: const SegmentId('s1'), offsetMs: i * 6000),
    );

final _sentences = [for (var i = 1; i <= 12; i++) _s(i)];

/// Ein Lauf, bei dem ein Abschnitt unverarbeitet blieb — der Fall, den M6b
/// erkennt und der bis zum Nutzer durchschlagen muss.
Summary _runWithGap() => Summary(
      id: const SummaryId('sum1'),
      recordingId: _recording,
      createdAt: DateTime(2026, 7, 30),
      result: GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Die Vorlesung behandelt Thema 1 ausführlich.',
            sources: [_sentences.first],
            isUncertain: false,
          ),
        ],
        rejected: const [],
        summaryRejected: false,
      ),
      gaps: const [
        UnprocessedSection(
          firstSentenceNumber: 7,
          lastSentenceNumber: 12,
          reason: 'Ausgabe abgeschnitten',
        ),
      ],
    );

Summary _completeRun() => Summary(
      id: const SummaryId('sum1'),
      recordingId: _recording,
      createdAt: DateTime(2026, 7, 30),
      result: GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Die Vorlesung behandelt Thema 1 ausführlich.',
            sources: [_sentences.first],
            isUncertain: false,
          ),
        ],
        rejected: const [],
        summaryRejected: false,
      ),
    );

Future<ProviderContainer> _pumpPage(
  WidgetTester tester,
  Summary run,
) async {
  final container = ProviderContainer(overrides: [
    transcriptProvider(_recording).overrideWith((ref) async => (
          sentences: _sentences,
          locator: AudioLocator(const []),
        )),
    runSummaryProvider.overrideWithValue((_) async => Ok(run)),
  ]);
  addTearDown(container.dispose);

  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(home: TranscriptPage(recordingId: _recording)),
  ));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('FEHLSTELLE erreicht die Oberfläche: der unverarbeitete '
      'Abschnitt wird angezeigt', (tester) async {
    await _pumpPage(tester, _runWithGap());

    await tester.tap(find.byKey(const Key('toggle-summary')));
    await tester.pumpAndSettle();

    expect(find.byType(SummaryView), findsOneWidget);
    expect(find.byKey(const Key('summary-incomplete')), findsOneWidget,
        reason: 'SummaryRun.isIncomplete darf nicht im Datenmodell versanden — '
            'sonst ist der stille Verlust nur vom Parser ins UI verschoben');
    expect(find.textContaining('Satz 7–12'), findsOneWidget);
  });

  testWidgets('vollständiger Lauf zeigt keinen Fehlstellen-Hinweis',
      (tester) async {
    await _pumpPage(tester, _completeRun());

    await tester.tap(find.byKey(const Key('toggle-summary')));
    await tester.pumpAndSettle();

    expect(find.byType(SummaryView), findsOneWidget);
    expect(find.byKey(const Key('summary-incomplete')), findsNothing);
    expect(find.byKey(const Key('grounding-disclosure')), findsOneWidget);
  });

  testWidgets('erneutes Öffnen startet das 7B-Modell NICHT noch einmal',
      (tester) async {
    var runs = 0;
    final container = ProviderContainer(overrides: [
      transcriptProvider(_recording).overrideWith((ref) async => (
            sentences: _sentences,
            locator: AudioLocator(const []),
          )),
      runSummaryProvider.overrideWithValue((_) async {
        runs++;
        return Ok(_completeRun());
      }),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: TranscriptPage(recordingId: _recording)),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('toggle-summary')));
    await tester.pumpAndSettle();
    // Zurück ins Transkript und wieder zur Zusammenfassung.
    await tester.tap(find.byKey(const Key('toggle-summary')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('toggle-summary')));
    await tester.pumpAndSettle();

    expect(runs, 1,
        reason: 'ein zweiter Lauf kostet auf dem FLOOR Minuten und wäre für '
            'denselben Text sinnlos');
    expect(find.byType(SummaryView), findsOneWidget);
  });

  testWidgets('scheitert der Lauf, wird das gesagt — nicht leer angezeigt',
      (tester) async {
    final container = ProviderContainer(overrides: [
      transcriptProvider(_recording).overrideWith((ref) async => (
            sentences: _sentences,
            locator: AudioLocator(const []),
          )),
      runSummaryProvider.overrideWithValue((_) async => Err(const AppError(
            code: ErrorCodes.modelNotLoaded,
            userMessage: 'Das Sprachmodell ließ sich nicht laden.',
          ))),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: TranscriptPage(recordingId: _recording)),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('toggle-summary')));
    await tester.pumpAndSettle();

    expect(find.textContaining('ließ sich nicht laden'), findsOneWidget);
    expect(find.byType(SummaryView), findsNothing,
        reason: 'eine leere Zusammenfassung sähe aus wie „nichts zu sagen"');
  });
}
