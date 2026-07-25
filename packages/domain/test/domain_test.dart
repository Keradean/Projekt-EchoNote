import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';
import 'package:test/test.dart';

void main() {
  test('domain bleibt framework-frei (kein Flutter-Import)', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      if (src.contains('package:flutter/') || src.contains('package:flutter_')) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty, reason: 'Flutter-Imports gefunden: $offenders');
  });

  test('ConfidencePolicy markiert unter Schwelle als unsicher', () {
    const policy = ConfidencePolicy(uncertaintyThreshold: 0.6);
    expect(policy.isUncertain(0.4), isTrue);
    expect(policy.isUncertain(0.95), isFalse);
  });

  test('Entitäten tragen Nachvollziehbarkeit (audioRef)', () {
    const ref = AudioRef(segmentId: SegmentId('s1'), offsetMs: 1200);
    final sentence = TranscriptSentence(
      id: const SentenceId('x1'),
      recordingId: const RecordingId('r1'),
      segmentId: const SegmentId('s1'),
      text: 'Test',
      startMs: 1000,
      endMs: 2000,
      confidence: 0.9,
      audioRef: ref,
    );
    expect(sentence.audioRef.offsetMs, 1200);
    expect(sentence.isUncertain, isFalse);
  });
}
