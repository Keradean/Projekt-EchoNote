/// M7: Das exportierte Dokument muss **ohne die App** ehrlich sein.
///
/// Geprüft wird nicht „es kommt Text heraus", sondern dass genau die
/// unbequemen Teile mitgehen: Belege je Aussage, `[Unklare Passage]`-Marken,
/// verworfene Aussagen mit Grund, Fehlstellen und der Disclosure-Hinweis. Ein
/// glattgebügelter Export wäre die bequemste Stelle, an der das
/// Anti-Halluzinations-Versprechen still verloren geht.
library;

import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_export/echonote_export.dart';
import 'package:test/test.dart';

TranscriptSentence _s(int i, String text, {bool uncertain = false}) =>
    TranscriptSentence(
      id: SentenceId('x$i'),
      recordingId: const RecordingId('r1'),
      segmentId: const SegmentId('s1'),
      text: text,
      startMs: i * 10000,
      endMs: i * 10000 + 4000,
      confidence: uncertain ? 0.31 : 0.94,
      audioRef: AudioRef(segmentId: const SegmentId('s1'), offsetMs: i * 10000),
      isUncertain: uncertain,
      model: 'whisper-large-v3-turbo',
    );

final _sentences = [
  _s(1, 'Ein Prozess ist ein Programm in Ausführung.'),
  _s(2, 'Round Robin nutzt ein festes Zeitquantum von 20 Millisekunden.'),
  _s(3, 'Er hat spätantike Erasmus', uncertain: true),
];

ExportBundle _bundle({Summary? summary, bool withSummary = true}) => ExportBundle(
      exportedAt: DateTime(2026, 7, 30, 14, 5),
      project: Project(
        id: const ProjectId('p1'),
        name: 'Betriebssysteme',
        createdAt: DateTime(2026, 4, 1),
        storagePath: '/home/dennis/EchoNote',
      ),
      recordings: [
        RecordingExport(
          recording: Recording(
            id: const RecordingId('r1'),
            projectId: const ProjectId('p1'),
            title: 'Vorlesung 3 — Scheduling',
            startedAt: DateTime(2026, 4, 15, 10, 15),
          ),
          segments: const [
            Segment(
              id: SegmentId('s1'),
              recordingId: RecordingId('r1'),
              index: 1,
              filePath: '/home/dennis/EchoNote/audio/part_0001.opus',
              startMs: 0,
              endMs: 300000,
              finalized: true,
            ),
          ],
          sentences: _sentences,
          summary: withSummary ? (summary ?? _summary()) : null,
        ),
      ],
    );

Summary _summary({
  List<UnprocessedSection> gaps = const [
    UnprocessedSection(
      firstSentenceNumber: 41,
      lastSentenceNumber: 84,
      reason: 'Ausgabe abgeschnitten',
    ),
  ],
}) =>
    Summary(
      id: const SummaryId('sum1'),
      recordingId: const RecordingId('r1'),
      createdAt: DateTime(2026, 4, 15, 11, 2),
      model: 'qwen2.5-7b-instruct-q4',
      result: GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Ein Prozess ist ein Programm in Ausführung.',
            sources: [_sentences[0]],
            isUncertain: false,
          ),
          GroundedClaim(
            text: 'Round Robin arbeitet mit einem festen Zeitquantum.',
            sources: [_sentences[1], _sentences[2]],
            isUncertain: true,
          ),
        ],
        rejected: const [
          RejectedClaim(
            text: 'Die Klausur findet am 22. Mai statt.',
            reason: RejectionReason.unsupportedFact,
            offendingToken: '22',
          ),
        ],
        summaryRejected: false,
      ),
      gaps: gaps,
    );

void main() {
  group('Markdown trägt die Vorbehalte mit', () {
    late String md;
    setUp(() => md = renderMarkdown(_bundle()));

    test('Disclosure steht IM Dokument, nicht nur im UI', () {
      expect(md, contains(GroundingDisclosure.text));
      expect(md, contains('Wortlaut'));
      expect(md, contains('Sinn'),
          reason: 'die Negations-Lücke muss auch der Leser der Datei kennen');
    });

    test('jede Aussage trägt ihre Belege mit Zeit UND Wortlaut', () {
      expect(md, contains('- Ein Prozess ist ein Programm in Ausführung.'));
      expect(md, contains('Beleg 00:00:10 — „Ein Prozess ist ein Programm'));
      // Zwei Quellen → zwei Belegzeilen. Ein Verweis auf die App wäre außerhalb
      // des Programms wertlos, deshalb steht der Wortlaut mit im Dokument.
      expect(md, contains('Beleg 00:00:20 — „Round Robin nutzt ein festes'));
      expect(md, contains('Beleg 00:00:30 — „Er hat spätantike Erasmus"'));
    });

    test('geerbte Unsicherheit ist an der Aussage vermerkt', () {
      expect(md, contains('Stützt sich auf eine unsicher erkannte Passage'));
    });

    test('unsichere Transkriptstellen tragen das Format aus Kap. 11', () {
      expect(md, contains('[Unklare Passage 00:00:30]'),
          reason: 'exakt das Format, das auch die App zeigt');
      expect(md, isNot(contains('[Unklare Passage 00:00:10]')),
          reason: 'sichere Sätze bleiben unmarkiert');
    });

    test('verworfene Aussagen stehen mit Grund im Dokument', () {
      expect(md, contains('Verworfen, weil nicht belegbar:** 1 Aussage'));
      expect(md, contains('Die Klausur findet am 22. Mai statt.'));
      expect(md, contains('Angabe „22" kommt in den Quellsätzen nicht vor'));
    });

    test('UNVOLLSTÄNDIG steht VOR den Aussagen, nicht als Fußnote', () {
      expect(md, contains('Unvollständig'));
      expect(md, contains('Sätze 41–84: Ausgabe abgeschnitten'));
      expect(md.indexOf('Unvollständig'),
          lessThan(md.indexOf('- Ein Prozess ist ein Programm')),
          reason: 'ein Hinweis am Ende käme zu spät — die Datei würde vorher '
              'als vollständig gelesen');
    });

    test('vollständige Zusammenfassung trägt KEINEN Unvollständig-Hinweis', () {
      final complete = renderMarkdown(_bundle(summary: _summary(gaps: const [])));
      expect(complete, isNot(contains('Unvollständig')));
    });

    test('fehlende Zusammenfassung wird benannt, nicht weggelassen', () {
      final md = renderMarkdown(_bundle(withSummary: false));
      expect(md, contains('noch keine Zusammenfassung'));
      expect(md, contains('### Transkript'),
          reason: 'das Transkript geht trotzdem mit');
    });
  });

  group('JSON ist verlustfrei', () {
    test('Hin- und Rückweg ergeben dasselbe Artefakt', () {
      final before = _bundle();
      final after = bundleFromJson(renderJson(before));

      expect(after.project.name, before.project.name);
      expect(after.disclosure, before.disclosure);

      final r = after.recordings.single;
      expect(r.recording.title, 'Vorlesung 3 — Scheduling');
      expect(r.segments.single.filePath, endsWith('part_0001.opus'));
      expect(r.sentences.map((s) => s.text),
          before.recordings.single.sentences.map((s) => s.text));

      // Der Kern: Die Belegkette übersteht den Weg durch die Datei.
      final claims = r.summary!.result.accepted;
      expect(claims, hasLength(2));
      expect(claims.last.sources.map((s) => s.id.value), ['x2', 'x3']);
      expect(claims.last.sources.last.audioRef.offsetMs, 30000,
          reason: 'ohne audio_ref wäre der Beleg nach dem Export nicht mehr '
              'auffindbar');
      expect(claims.last.isUncertain, isTrue);

      expect(r.summary!.result.rejected.single.offendingToken, '22');
      expect(r.summary!.isIncomplete, isTrue);
      expect(r.summary!.gaps.single.lastSentenceNumber, 84);
    });

    test('Unsicherheit ist im JSON ausdrücklich markiert', () {
      final json = renderJson(_bundle());
      expect(json, contains('"isUncertain": true'));
      expect(json, contains('[Unklare Passage 00:00:30]'),
          reason: 'auch die Maschinenfassung nennt die Marke im Klartext');
      expect(json, contains('"isIncomplete": true'));
      expect(json, contains('"disclosure"'));
    });

    test('fremdes Format wird abgelehnt statt halb gelesen', () {
      expect(() => bundleFromJson('{"format":"irgendwas","version":1}'),
          throwsA(isA<FormatException>()));
    });
  });

  group('Golden', () {
    test('Markdown entspricht der abgelegten Fassung', () {
      final golden = File('test/golden/export_beispiel.md');
      final rendered = renderMarkdown(_bundle());

      // Die Golden-Datei ist die **von Hand gelesene** Fassung: Sie hält fest,
      // wie ein Export tatsächlich aussieht, damit eine Formatänderung
      // auffällt statt sich einzuschleichen. Neu schreiben nur bewusst:
      //   UPDATE_GOLDEN=1 dart test test/render_test.dart
      if (Platform.environment['UPDATE_GOLDEN'] == '1') {
        golden.parent.createSync(recursive: true);
        golden.writeAsStringSync(rendered);
      }

      expect(golden.existsSync(), isTrue,
          reason: 'Golden-Datei fehlt — sie ist die menschlich geprüfte Fassung');
      expect(rendered, golden.readAsStringSync());
    });
  });
}
