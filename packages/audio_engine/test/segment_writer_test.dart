import 'dart:io';
import 'dart:typed_data';

import 'package:echonote_audio_engine/echonote_audio_engine.dart';
import 'package:echonote_domain/echonote_domain.dart';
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

/// Encoder mit spürbarer Laufzeit — bildet die reale ffmpeg-Latenz nach.
final class _SlowEncoder implements OpusEncoder {
  const _SlowEncoder(this.delay);
  final Duration delay;
  @override
  Future<void> encode({
    required String pcmPath,
    required String opusPath,
  }) async {
    await Future<void>.delayed(delay);
    await File(pcmPath).copy(opusPath);
  }
}

Uint8List _pcmOfMs(int ms) => Uint8List(PcmFormat.bytesForMs(ms));

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('echonote_seg_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('PCM-Format: 16 kHz mono s16le = 32000 Bytes/s', () {
    expect(PcmFormat.bytesPerSecond, 32000);
    expect(PcmFormat.bytesForMs(5000), 160000);
    expect(PcmFormat.msForBytes(32000), 1000);
  });

  test('rollt exakt an der Segmentgrenze und führt die Zeitachse fort', () async {
    final w = SegmentWriter(
      audioDir: tmp.path,
      encoder: const _CopyEncoder(),
      segmentDuration: const Duration(seconds: 2),
      fsyncInterval: const Duration(milliseconds: 500),
    );
    await w.open();
    final seen = <SegmentInfo>[];
    w.segments.listen(seen.add);

    // 5 s in 500-ms-Blöcken → 2 volle Segmente (à 2 s) + 1 s offen
    for (var i = 0; i < 10; i++) {
      await w.add(_pcmOfMs(500));
    }
    await Future<void>.delayed(Duration.zero);

    expect(seen, hasLength(2));
    expect(seen[0].index, 1);
    expect(seen[0].startMs, 0);
    expect(seen[0].endMs, 2000);
    expect(seen[1].startMs, 2000);
    expect(seen[1].endMs, 4000);
    expect(seen.every((s) => s.sha256.length == 64), isTrue);
    expect(seen.every((s) => !s.recovered), isTrue);

    // Abschluss schreibt den Rest (1 s) als letztes Segment
    final last = await w.close();
    expect(last, isNotNull);
    expect(last!.index, 3);
    expect(last.durationMs, 1000);

    final opus = tmp
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.opus'))
        .toList();
    expect(opus, hasLength(3));
    // Keine Scratch-Reste nach sauberem Abschluss
    expect(
      Directory(scratchDirOf(tmp.path))
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.pcm')),
      isEmpty,
    );
  });

  test('Segmentdateien tragen fortlaufende, gepolsterte Namen', () async {
    final w = SegmentWriter(
      audioDir: tmp.path,
      encoder: const _CopyEncoder(),
      segmentDuration: const Duration(seconds: 1),
      fsyncInterval: const Duration(milliseconds: 500),
    );
    await w.open();
    await w.add(_pcmOfMs(2000));
    await w.close();

    final names = tmp
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((n) => n.endsWith('.opus'))
        .toList()
      ..sort();
    expect(names, ['part_0001.opus', 'part_0002.opus']);
  });

  test('Recovery stellt liegengebliebenes Scratch als Segment her', () async {
    // Absturz simulieren: Scratch-Datei ohne Finalisierung hinterlassen.
    final scratch = Directory(scratchDirOf(tmp.path))..createSync(recursive: true);
    File('${scratch.path}/seg_0003.pcm').writeAsBytesSync(_pcmOfMs(1500));

    final recovered = await RecoveryService(
      audioDir: tmp.path,
      encoder: const _CopyEncoder(),
    ).recover(timelineStartMs: 4000);

    expect(recovered, hasLength(1));
    expect(recovered.single.index, 3);
    expect(recovered.single.recovered, isTrue);
    expect(recovered.single.startMs, 4000);
    expect(recovered.single.endMs, 5500);
    expect(File('${tmp.path}/part_0003.opus').existsSync(), isTrue);
    expect(File('${scratch.path}/seg_0003.pcm').existsSync(), isFalse);
  });

  test(
      'REGRESSION: nebenläufige add()-Aufrufe während des Encodings gehen nicht verloren',
      () async {
    // Reproduziert den Bug, den erst der echte ffmpeg-Pfad zeigte: Stream.listen
    // wartet async-Callbacks nicht ab → ein Chunk traf mitten im Rollover auf ein
    // geschlossenes Scratch ("Null check operator used on a null value").
    final w = SegmentWriter(
      audioDir: tmp.path,
      encoder: const _SlowEncoder(Duration(milliseconds: 60)),
      segmentDuration: const Duration(seconds: 1),
      fsyncInterval: const Duration(milliseconds: 200),
    );
    await w.open();
    final seen = <SegmentInfo>[];
    w.segments.listen(seen.add);

    // Feuern OHNE await – exakt das Verhalten von Stream.listen.
    final futures = <Future<void>>[];
    for (var i = 0; i < 20; i++) {
      futures.add(w.add(_pcmOfMs(250))); // 20 × 250 ms = 5 s → 5 Rollovers
    }
    await Future.wait(futures);
    await w.close();

    var totalMs = 0;
    for (final f in tmp.listSync().whereType<File>()) {
      if (f.path.endsWith('.opus')) {
        totalMs += PcmFormat.msForBytes(f.lengthSync());
      }
    }
    expect(totalMs, 5000, reason: 'kein Byte darf beim Rollover verloren gehen');
    expect(seen, hasLength(5));
    // Zeitachse lückenlos und aufsteigend
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i].startMs, seen[i - 1].endMs);
    }
  });

  test('Pause finalisiert das laufende Segment (saubere Grenze), Resume setzt fort',
      () async {
    final c = AudioRecordingController(
      audioDir: tmp.path,
      source: FakePcmSource(chunkMs: 50),
      encoder: const _CopyEncoder(),
      segmentDuration: const Duration(seconds: 30), // rollt im Test nicht von selbst
      fsyncInterval: const Duration(milliseconds: 100),
    );
    addTearDown(c.dispose);

    final seen = <SegmentInfo>[];
    c.segments.listen(seen.add);

    await c.start(const ProjectId('p'));
    await Future<void>.delayed(const Duration(milliseconds: 600));

    await c.pause();
    expect(c.state, RecordingStatus.paused);
    expect(seen, hasLength(1), reason: 'Pause schließt das offene Segment ab');
    final atPause = seen.single.endMs;

    await c.resume();
    expect(c.state, RecordingStatus.recording);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await c.stop();

    expect(c.state, RecordingStatus.done);
    expect(seen.length, greaterThanOrEqualTo(2));
    // Zeitachse läuft lückenlos weiter
    expect(seen[1].startMs, atPause);
  });
}
