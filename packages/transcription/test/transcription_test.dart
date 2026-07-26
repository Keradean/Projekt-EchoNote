import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:test/test.dart';

/// Runner-Fake: liefert feste JSON-Fixtures → Tests brauchen weder Modell noch Binary.
final class _FakeRunner implements WhisperRunner {
  _FakeRunner(this.json);
  final Map<String, dynamic> json;
  int calls = 0;

  @override
  Future<Map<String, dynamic>> run({
    required String audioPath,
    required String language,
    required bool vad,
  }) async {
    calls++;
    return json;
  }
}

Map<String, dynamic> _seg(
  String text,
  int from,
  int to,
  List<double> tokenProbs, {
  bool withSpecial = true,
}) =>
    {
      'offsets': {'from': from, 'to': to},
      'text': text,
      'tokens': [
        if (withSpecial) {'text': '[_BEG_]', 'p': 0.99},
        for (final p in tokenProbs) {'text': 'w', 'p': p},
      ],
    };

void main() {
  group('JSON-Parsing', () {
    test('liest Offsets und mittelt Token-Wahrscheinlichkeiten', () {
      final parsed = parseWhisperJson({
        'transcription': [
          _seg(' Ein Prozess ist ein Programm.', 0, 3000, [0.9, 0.8, 1.0]),
        ],
      });
      expect(parsed, hasLength(1));
      expect(parsed.single.text, 'Ein Prozess ist ein Programm.');
      expect(parsed.single.fromMs, 0);
      expect(parsed.single.toMs, 3000);
      // Sonder-Token [_BEG_] (p=0.99) darf die Confidence NICHT beschönigen.
      expect(parsed.single.confidence, closeTo(0.9, 0.001));
    });

    test('ignoriert leere Segmente und fehlerhafte Einträge', () {
      final parsed = parseWhisperJson({
        'transcription': [
          _seg('   ', 0, 100, [0.9]),
          'kaputt',
          {'text': 'ohne offsets'},
          _seg('gültig', 500, 900, [0.5]),
        ],
      });
      expect(parsed, hasLength(1));
      expect(parsed.single.text, 'gültig');
    });

    test('leere/fehlende Transkription liefert leere Liste', () {
      expect(parseWhisperJson({}), isEmpty);
      expect(parseWhisperJson({'transcription': []}), isEmpty);
    });
  });

  group('Wiederholungs-Guard (Spike-B-Befund)', () {
    test('schneidet echte Schleife ab und markiert sie als unsicher', () {
      // Reale Schleife aus Spike B (whisper small auf echter Vorlesung).
      const loop = 'Er hat spätantige Errasen.';
      final parsed = parseWhisperJson({
        'transcription': [
          _seg('Plotin.', 0, 1000, [0.9]),
          for (var i = 0; i < 8; i++)
            _seg(loop, 1000 + i * 500, 1500 + i * 500, [0.7]),
        ],
      });
      expect(parsed, hasLength(9));

      final r = cutRepetitionLoops(parsed);
      expect(r.hadLoop, isTrue);
      expect(r.loopsCut, 6, reason: '8 Wiederholungen − 2 erlaubte = 6 entfernt');
      expect(r.segments, hasLength(3));
      // Verbleibende Schleifen-Sätze sind als unsicher gekennzeichnet.
      final loopSegs = r.segments.where((s) => s.text == loop);
      expect(loopSegs, hasLength(2));
      expect(loopSegs.every((s) => s.confidence == 0), isTrue);
      // Der legitime Satz davor bleibt unangetastet.
      expect(r.segments.first.text, 'Plotin.');
      expect(r.segments.first.confidence, greaterThan(0));
    });

    test('normale Wiederholung (2×) gilt nicht als Schleife', () {
      final parsed = parseWhisperJson({
        'transcription': [
          _seg('Ja.', 0, 500, [0.9]),
          _seg('Ja.', 500, 1000, [0.9]),
        ],
      });
      final r = cutRepetitionLoops(parsed);
      expect(r.hadLoop, isFalse);
      expect(r.segments, hasLength(2));
    });

    test('Groß-/Kleinschreibung und Satzzeichen brechen die Erkennung nicht', () {
      final parsed = parseWhisperJson({
        'transcription': [
          for (var i = 0; i < 5; i++)
            _seg(i.isEven ? 'Das ist es.' : 'das ist es', i * 100, i * 100 + 90, [0.8]),
        ],
      });
      expect(cutRepetitionLoops(parsed).hadLoop, isTrue);
    });
  });

  group('Engine', () {
    test('bildet Sätze mit korrekter Zeitachse und audio_ref', () async {
      final runner = _FakeRunner({
        'transcription': [
          _seg('Erster Satz.', 0, 2000, [0.95]),
          _seg('Zweiter Satz.', 2000, 4000, [0.9]),
        ],
      });
      const engine = WhisperTranscriptionEngine.new;
      final e = engine(runner: runner);

      final out = await e
          .transcribe(const TranscribeRequest(
            segmentPath: '/x/part_0003.opus',
            segmentId: SegmentId('s3'),
            recordingId: RecordingId('r1'),
            segmentStartMs: 600000, // Segment beginnt bei 10:00
          ))
          .toList();

      expect(runner.calls, 1);
      expect(out, hasLength(2));
      // Segment-relative Zeiten sind auf die Gesamtzeitachse gehoben …
      expect(out.first.startMs, 600000);
      expect(out.last.startMs, 602000);
      expect(out.last.endMs, 604000);
      // … der audio_ref bleibt segment-relativ (Sprung in die Datei).
      expect(out.first.audioRef.segmentId.value, 's3');
      expect(out.last.audioRef.offsetMs, 2000);
      expect(out.first.recordingId.value, 'r1');
      expect(out.first.model, contains('whisper'));
      expect(out.map((s) => s.id.value).toSet(), hasLength(2));
    });

    test('markiert Sätze unter der Confidence-Schwelle als unsicher', () async {
      final runner = _FakeRunner({
        'transcription': [
          _seg('Sicher gesprochen.', 0, 1000, [0.95]),
          _seg('Undeutlich genuschelt.', 1000, 2000, [0.3]),
        ],
      });
      final e = WhisperTranscriptionEngine(
        runner: runner,
        policy: const ConfidencePolicy(uncertaintyThreshold: 0.6),
      );
      final out = await e
          .transcribe(const TranscribeRequest(segmentPath: '/x.opus'))
          .toList();

      expect(out.first.isUncertain, isFalse);
      expect(out.last.isUncertain, isTrue,
          reason: 'niedrige Confidence → [Unklare Passage]');
    });

    test('Schleife wird bis zur Domänen-Ebene als unsicher durchgereicht', () async {
      final runner = _FakeRunner({
        'transcription': [
          for (var i = 0; i < 6; i++) _seg('Wiederholung.', i * 300, i * 300 + 250, [0.8]),
        ],
      });
      final e = WhisperTranscriptionEngine(runner: runner);
      final out = await e
          .transcribe(const TranscribeRequest(segmentPath: '/x.opus'))
          .toList();

      expect(out, hasLength(2), reason: 'Schleife abgeschnitten');
      expect(out.every((s) => s.isUncertain), isTrue,
          reason: 'Schleifenreste sind als unsicher markiert');
    });
  });
}
