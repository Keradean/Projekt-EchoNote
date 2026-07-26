/// Dauerlauf-Harness (M2-Abnahme, manuell/CI-optional — kein Teil von `dart test`).
///
/// Schreibt echtzeit-getaktet über Stunden mit **echtem ffmpeg/libopus-Encoder** und
/// protokolliert Peak-RSS. Nutzt die Fake-PCM-Quelle: geprüft werden Schreiblast,
/// fsync-Kadenz, Segment-Rollover und Speicherstabilität — dafür ist kein echtes
/// Mikrofonsignal nötig (und es entsteht keine stundenlange Raumaufnahme).
///
/// Aufruf: `dart test/endurance_harness.dart AUSGABEDIR MINUTEN SEGMENTSEKUNDEN`
library;

import 'dart:io';

import 'package:echonote_audio_engine/echonote_audio_engine.dart';
import 'package:echonote_domain/echonote_domain.dart';

Future<void> main(List<String> args) async {
  final dir = Directory(args[0])..createSync(recursive: true);
  final minutes = int.parse(args[1]);
  final segmentSeconds = int.parse(args[2]);

  final c = AudioRecordingController(
    audioDir: dir.path,
    source: FakePcmSource(chunkMs: 100),
    encoder: const FfmpegOpusEncoder(), // echtes libopus
    segmentDuration: Duration(seconds: segmentSeconds),
    fsyncInterval: const Duration(seconds: 1),
  );

  var segments = 0;
  var audioMs = 0;
  c.segments.listen((s) {
    segments++;
    audioMs += s.durationMs;
  });

  final t0 = DateTime.now();
  await c.start(const ProjectId('endurance'));
  stdout.writeln('START ${t0.toIso8601String()} für ${minutes}min');

  var peakRssKb = 0;
  final deadline = t0.add(Duration(minutes: minutes));
  while (DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(seconds: 30));
    final rss = _rssKb();
    if (rss > peakRssKb) peakRssKb = rss;
    final el = DateTime.now().difference(t0).inSeconds;
    stdout.writeln('t=${el}s segmente=$segments audio=${audioMs ~/ 1000}s '
        'rss=${(rss / 1024).toStringAsFixed(0)}MB peak=${(peakRssKb / 1024).toStringAsFixed(0)}MB');
    await stdout.flush();
  }

  await c.stop();
  final wallMs = DateTime.now().difference(t0).inMilliseconds;

  var onDiskMs = 0;
  var files = 0;
  for (final f in dir.listSync().whereType<File>()) {
    if (f.path.endsWith('.opus')) {
      files++;
      onDiskMs += _durationMsOf(f.path);
    }
  }
  final scratchLeft = Directory(scratchDirOf(dir.path))
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.pcm'))
      .length;

  stdout.writeln('--- ERGEBNIS ---');
  stdout.writeln('Laufzeit:      ${wallMs ~/ 1000}s');
  stdout.writeln('Segmente:      $files (gemeldet: $segments)');
  stdout.writeln('Audio gemeldet: ${audioMs ~/ 1000}s');
  stdout.writeln('Audio auf Platte: ${onDiskMs ~/ 1000}s');
  stdout.writeln('Verlust:       ${(wallMs - audioMs) ~/ 1000}s');
  stdout.writeln('Scratch-Reste: $scratchLeft');
  stdout.writeln('Peak-RSS:      ${(peakRssKb / 1024).toStringAsFixed(0)} MB');
  await c.dispose();
  exit(0);
}

int _rssKb() {
  final line = File('/proc/self/status')
      .readAsLinesSync()
      .firstWhere((l) => l.startsWith('VmHWM'), orElse: () => 'VmHWM: 0 kB');
  return int.tryParse(line.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
}

int _durationMsOf(String path) {
  final r = Process.runSync('ffprobe', [
    '-v', 'error',
    '-show_entries', 'format=duration',
    '-of', 'csv=p=0',
    path,
  ]);
  final secs = double.tryParse('${r.stdout}'.trim()) ?? 0;
  return (secs * 1000).round();
}
