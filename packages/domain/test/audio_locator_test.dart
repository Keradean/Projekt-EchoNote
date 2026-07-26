import 'package:echonote_domain/echonote_domain.dart';
import 'package:test/test.dart';

/// Drei 5-Minuten-Segmente, wie die Aufnahme sie schreibt.
List<Segment> _segments() => const [
      Segment(
        id: SegmentId('s1'),
        recordingId: RecordingId('r1'),
        index: 1,
        filePath: 'part_0001.opus',
        startMs: 0,
        endMs: 300000,
      ),
      Segment(
        id: SegmentId('s2'),
        recordingId: RecordingId('r1'),
        index: 2,
        filePath: 'part_0002.opus',
        startMs: 300000,
        endMs: 600000,
      ),
      Segment(
        id: SegmentId('s3'),
        recordingId: RecordingId('r1'),
        index: 3,
        filePath: 'part_0003.opus',
        startMs: 600000,
        endMs: 900000,
      ),
    ];

TranscriptSentence _sentence({
  required String segmentId,
  required int startMs,
  required int offsetMs,
}) =>
    TranscriptSentence(
      id: const SentenceId('x'),
      recordingId: const RecordingId('r1'),
      segmentId: SegmentId(segmentId),
      text: 'Text',
      startMs: startMs,
      endMs: startMs + 2000,
      confidence: 0.9,
      audioRef: AudioRef(segmentId: SegmentId(segmentId), offsetMs: offsetMs),
    );

void main() {
  late AudioLocator locator;
  setUp(() => locator = AudioLocator(_segments()));

  test('Gesamtdauer über alle Segmente', () {
    expect(locator.totalDurationMs, 900000);
  });

  group('Satz → Datei + Offset', () {
    test('Satz im ersten Segment', () {
      final loc = locator.locateSentence(
        _sentence(segmentId: 's1', startMs: 12000, offsetMs: 12000),
      )!;
      expect(loc.filePath, 'part_0001.opus');
      expect(loc.offsetMs, 12000);
    });

    test('SEGMENTGRENZE: Satz im dritten Segment landet nicht bei Minute 10', () {
      // Gesamtzeit 612 s, aber in der Datei nur 12 s hinein.
      final loc = locator.locateSentence(
        _sentence(segmentId: 's3', startMs: 612000, offsetMs: 12000),
      )!;
      expect(loc.filePath, 'part_0003.opus');
      expect(loc.offsetMs, 12000,
          reason: 'die Gesamtzeit darf NICHT an den Player gehen — sonst '
              'springt der Klick um zehn Minuten daneben');
      // Rückrechnung ergibt wieder die Gesamtzeit.
      expect(locator.toAbsolute(loc), 612000);
    });

    test('unbekanntes Segment liefert null statt falscher Position', () {
      expect(
        locator.locateSentence(
          _sentence(segmentId: 'gibtsnicht', startMs: 0, offsetMs: 0),
        ),
        isNull,
      );
    });

    test('Offset jenseits der Segmentlänge wird begrenzt', () {
      final loc = locator.locateSentence(
        _sentence(segmentId: 's1', startMs: 0, offsetMs: 999999),
      )!;
      expect(loc.offsetMs, 300000);
    });
  });

  group('absolute Zeit → Datei + Offset', () {
    test('Anfang, Mitte, Ende der Aufnahme', () {
      expect(locator.locateAbsolute(0)!.filePath, 'part_0001.opus');
      expect(locator.locateAbsolute(0)!.offsetMs, 0);

      final mid = locator.locateAbsolute(450000)!;
      expect(mid.filePath, 'part_0002.opus');
      expect(mid.offsetMs, 150000);

      final end = locator.locateAbsolute(900000)!;
      expect(end.filePath, 'part_0003.opus');
      expect(end.offsetMs, 300000);
    });

    test('GRENZFALL: exakt auf der Segmentgrenze gehört zum FOLGE-Segment', () {
      // 300000 ist Ende von s1 und Anfang von s2 — es darf nur EINE Antwort geben.
      final atBoundary = locator.locateAbsolute(300000)!;
      expect(atBoundary.filePath, 'part_0002.opus');
      expect(atBoundary.offsetMs, 0);

      // Eine Millisekunde davor gehört noch zum vorherigen Segment.
      final justBefore = locator.locateAbsolute(299999)!;
      expect(justBefore.filePath, 'part_0001.opus');
      expect(justBefore.offsetMs, 299999);
    });

    test('Zeitpunkt außerhalb der Aufnahme liefert null', () {
      expect(locator.locateAbsolute(-1), isNull);
      expect(locator.locateAbsolute(900001), isNull);
    });

    test('Hin- und Rückrechnung ist über alle Segmente verlustfrei', () {
      for (final t in [0, 1, 299999, 300000, 300001, 599999, 600000, 899999]) {
        final loc = locator.locateAbsolute(t)!;
        expect(locator.toAbsolute(loc), t, reason: 'bei $t ms');
      }
    });
  });

  group('Konsistenzprüfung der beiden Zeitachsen', () {
    test('konsistenter Satz hat Abweichung 0', () {
      // Segment s2 beginnt bei 300000; Satz bei 312000 → Offset muss 12000 sein.
      expect(
        locator.consistencyDeltaMs(
          _sentence(segmentId: 's2', startMs: 312000, offsetMs: 12000),
        ),
        0,
      );
    });

    test('vertauschte Zeitachse fällt auf (Gesamtzeit als Offset gespeichert)', () {
      final delta = locator.consistencyDeltaMs(
        _sentence(segmentId: 's2', startMs: 312000, offsetMs: 312000),
      );
      expect(delta, 300000,
          reason: 'genau dieser Fehler würde den Klick still verschieben');
    });
  });

  test('unsortierte Segmente werden korrekt geordnet', () {
    final shuffled = AudioLocator([
      _segments()[2],
      _segments()[0],
      _segments()[1],
    ]);
    expect(shuffled.segments.map((s) => s.index), [1, 2, 3]);
    expect(shuffled.locateAbsolute(450000)!.filePath, 'part_0002.opus');
  });
}
