/// M2-ABNAHME: der Kill-Test.
///
/// Ein echter Kindprozess nimmt auf und wird mit **SIGKILL** hart abgeschossen
/// (kein Cleanup, keine Chance auf sauberes Schließen — der realistische Absturz).
/// Danach muss die Recovery die Aufnahme bis auf wenige Sekunden wiederherstellen.
library;

import 'dart:async';
import 'dart:io';

import 'package:echonote_audio_engine/echonote_audio_engine.dart';
import 'package:test/test.dart';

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

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('echonote_kill_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test(
    'SIGKILL während der Aufnahme: Verlust ≤ wenige Sekunden, Rest intakt',
    () async {
      const segmentSeconds = 2; // kurze Segmente → mehrere Rollovers im Test
      const fsyncMillis = 200;
      const runSeconds = 7;

      final proc = await Process.start(
        Platform.resolvedExecutable, // dart
        [
          'run',
          'test/kill_harness.dart',
          tmp.path,
          '$segmentSeconds',
          '$fsyncMillis',
        ],
      );
      addTearDown(() => proc.kill(ProcessSignal.sigkill));

      // Auf "READY" warten (Aufnahme läuft), dann definierte Zeit laufen lassen.
      final ready = Completer<void>();
      proc.stdout.transform(const SystemEncoding().decoder).listen((s) {
        if (s.contains('READY') && !ready.isCompleted) ready.complete();
      });
      unawaited(proc.stderr.drain<void>());
      await ready.future.timeout(const Duration(seconds: 60));

      final killedAt = DateTime.now();
      await Future<void>.delayed(const Duration(seconds: runSeconds));

      // HARTER Abschuss — kein Signal-Handler, kein Flush, kein close().
      proc.kill(ProcessSignal.sigkill);
      await proc.exitCode;
      final recordedMs =
          DateTime.now().difference(killedAt).inMilliseconds;

      // --- Zustand direkt nach dem Absturz ---
      final finalizedBefore = tmp
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.opus'))
          .length;
      final scratchLeft = Directory(scratchDirOf(tmp.path))
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.pcm'))
          .toList();

      expect(finalizedBefore, greaterThanOrEqualTo(2),
          reason: 'fertige Segmente müssen den Absturz überleben');
      expect(scratchLeft, hasLength(1),
          reason: 'genau das offene Segment bleibt als Scratch liegen');

      // --- Recovery ---
      final recovered = await RecoveryService(
        audioDir: tmp.path,
        encoder: const _CopyEncoder(),
      ).recover();

      expect(recovered, hasLength(1));
      expect(recovered.single.recovered, isTrue);
      expect(
        Directory(scratchDirOf(tmp.path))
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.pcm')),
        isEmpty,
        reason: 'Scratch ist nach der Recovery aufgeräumt',
      );

      // --- Verlustbilanz ---
      var totalMs = 0;
      for (final f in tmp.listSync().whereType<File>()) {
        if (f.path.endsWith('.opus')) {
          totalMs += PcmFormat.msForBytes(f.lengthSync());
        }
      }
      final lostMs = recordedMs - totalMs;

      expect(totalMs, greaterThan(0));
      expect(
        lostMs,
        lessThanOrEqualTo(3000),
        reason: 'Verlust muss im Sekundenbereich bleiben '
            '(aufgenommen ~${recordedMs}ms, gerettet ${totalMs}ms)',
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
