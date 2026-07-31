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

  group('Recording.copyWith', () {
    final voll = Recording(
      id: const RecordingId('rec-1'),
      projectId: const ProjectId('p1'),
      title: 'Aufnahme vom 30.07.2026, 22:56',
      startedAt: DateTime(2026, 7, 30, 22, 56),
      endedAt: DateTime(2026, 7, 30, 23, 5),
      durationMs: 539000,
      status: RecordingStatus.done,
      sampleRate: 16000,
      channels: 1,
    );

    test('ändert genau ein Feld und lässt ALLE anderen unangetastet', () {
      // Der Grund für diesen Test: `upsert` schreibt die ganze Zeile. Ein Feld,
      // das beim Umbenennen verlorengeht, ist nicht „nicht geändert", sondern
      // **gelöscht** — und zwar still.
      final umbenannt = voll.copyWith(title: 'Vorlesung 3 — Halbleiter');

      expect(umbenannt.title, 'Vorlesung 3 — Halbleiter');
      expect(umbenannt.id, voll.id, reason: 'die ID ist der Speicherort');
      expect(umbenannt.projectId, voll.projectId);
      expect(umbenannt.startedAt, voll.startedAt);
      expect(umbenannt.endedAt, voll.endedAt);
      expect(umbenannt.durationMs, voll.durationMs);
      expect(umbenannt.status, voll.status);
      expect(umbenannt.sampleRate, voll.sampleRate);
      expect(umbenannt.channels, voll.channels);
    });

    test('die ID lässt sich nicht ändern', () {
      // Kein Parameter dafür — der Ordnername hängt daran (`audioDirFor`).
      // Dieser Test hält die Absicht fest, damit sie beim nächsten Erweitern
      // nicht versehentlich aufgeweicht wird.
      expect(voll.copyWith(projectId: const ProjectId('p2')).id, voll.id);
    });

    test('Verschieben ändert nur die Projektzuordnung (Vorgriff auf 5.3)', () {
      final verschoben = voll.copyWith(projectId: const ProjectId('p2'));
      expect(verschoben.projectId.value, 'p2');
      expect(verschoben.id, voll.id);
      expect(verschoben.startedAt, voll.startedAt);
      expect(verschoben.durationMs, voll.durationMs);
    });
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
