/// Kill-Test-Opfer (M2-Abnahme): nimmt echtzeit-getaktet auf, bis es hart
/// abgeschossen wird. Wird von `kill_recovery_test.dart` als Kindprozess gestartet.
///
/// Aufruf: `dart test/kill_harness.dart AUDIODIR SEGSECONDS FSYNCMS`
library;

import 'dart:io';

import 'package:echonote_audio_engine/echonote_audio_engine.dart';
import 'package:echonote_domain/echonote_domain.dart';

Future<void> main(List<String> args) async {
  final audioDir = args[0];
  final segmentSeconds = int.parse(args[1]);
  final fsyncMillis = int.parse(args[2]);

  final controller = AudioRecordingController(
    audioDir: audioDir,
    source: FakePcmSource(chunkMs: 100),
    // Fake-Encoder: kopiert PCM 1:1. Hält den Test unabhängig von ffmpeg und
    // macht die Byte-Bilanz exakt prüfbar.
    encoder: const _CopyEncoder(),
    segmentDuration: Duration(seconds: segmentSeconds),
    fsyncInterval: Duration(milliseconds: fsyncMillis),
  );

  await controller.start(const ProjectId('kill-test'));

  // Signalisiert dem Test: Aufnahme läuft.
  stdout.writeln('READY');
  await stdout.flush();

  // Läuft, bis der Test SIGKILL schickt.
  await Future<void>.delayed(const Duration(minutes: 10));
}

final class _CopyEncoder implements OpusEncoder {
  const _CopyEncoder();

  @override
  Future<void> encode({
    required String pcmPath,
    required String opusPath,
  }) async {
    await File(pcmPath).copy(opusPath);
  }
}
