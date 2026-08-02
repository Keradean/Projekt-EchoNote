/// REAL-PATH: dieselbe Verdrahtung, beide Rechenwerke, echtes Audio.
///
/// Zwei Läufe durch die **echte** DI (Profil → Runner → Engine), unterschieden
/// nur durch `forceCpu`:
///
/// 1. Voreinstellung → CUDA-Binary → schnell.
/// 2. `forceCpu: true` → CPU-Binary **und** `-ng` → langsam.
///
/// Geprüft wird beides zusammen: dass die Wahl greift **und** dass sie
/// tatsächlich etwas ändert. Ein Test, der nur das Profil ansieht, könnte grün
/// bleiben, während in Wahrheit immer dasselbe Binary rechnet.
///
/// Läuft nur mit den echten Modellen aus dem Entwickler-Cache; sonst schweigt
/// er, statt rot zu werden.
library;

import 'dart:io';

import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';
String get _cpuBin => '$_cache/whisper.cpp/build/bin/whisper-cli';
String get _cudaBin => '$_cache/whisper.cpp/build-cuda/bin/whisper-cli';
String get _model => '$_cache/models/ggml-large-v3-turbo.bin';
String get _quelle => '$_cache/audio/slice_10min.wav';

void main() {
  final bereit = [_cpuBin, _cudaBin, _model, _quelle]
      .every((p) => File(p).existsSync());

  late Directory tmp;
  late String wav;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('echonote_gpu_');
    wav = '${tmp.path}/kurz.wav';
    if (!bereit) return;
    final ff = await Process.run('ffmpeg', [
      '-hide_banner', '-loglevel', 'error', '-y',
      '-ss', '60', '-t', '20', '-i', _quelle,
      '-ar', '16000', '-ac', '1', wav,
    ]);
    expect(ff.exitCode, 0, reason: 'Testaudio nicht erzeugbar');
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  ProviderContainer container({required bool forceCpu}) {
    final c = ProviderContainer(overrides: [
      configProvider.overrideWithValue(EchoNoteConfig(
        storageDir: tmp.path,
        whisperBinary: _cpuBin,
        whisperCudaBinary: _cudaBin,
        whisperModel: _model,
        vadModel: '$_cache/models/ggml-silero-v5.1.2.bin',
        llamaBinary: '',
        llmModel: '',
        forceCpu: forceCpu,
      )),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  Future<({RuntimeProfile profil, int ms, int saetze})> lauf(
      {required bool forceCpu}) async {
    final c = container(forceCpu: forceCpu);
    final profil = c.read(runtimeProfileProvider);
    final engine = c.read(transcriptionEngineProvider);

    final start = DateTime.now();
    final saetze = await engine
        .transcribe(TranscribeRequest(
          segmentPath: wav,
          segmentId: const SegmentId('s1'),
          recordingId: const RecordingId('r1'),
          segmentStartMs: 0,
          language: 'de',
          vad: true,
        ))
        .toList();
    return (
      profil: profil,
      ms: DateTime.now().difference(start).inMilliseconds,
      saetze: saetze.length,
    );
  }

  test('REAL: GPU-Weg und erzwungener CPU-Weg — beide tragen, GPU ist deutlich '
      'schneller', () async {
    final gpu = await lauf(forceCpu: false);
    final cpu = await lauf(forceCpu: true);

    // ignore: avoid_print
    print('GPU : ${gpu.profil.label} über ${gpu.profil.whisperBinary.split('/').last}'
        ' (${gpu.profil.reason}) — ${gpu.ms} ms, ${gpu.saetze} Sätze');
    // ignore: avoid_print
    print('CPU : ${cpu.profil.label} über ${cpu.profil.whisperBinary.split('/').last}'
        ' (${cpu.profil.reason}) — ${cpu.ms} ms, ${cpu.saetze} Sätze');
    // ignore: avoid_print
    print('Faktor: ${(cpu.ms / gpu.ms).toStringAsFixed(1)}x');

    // --- Die Wahl ---
    expect(gpu.profil.accelerator, Accelerator.cuda);
    expect(gpu.profil.whisperBinary, _cudaBin);
    expect(cpu.profil.accelerator, Accelerator.cpuOnly);
    expect(cpu.profil.whisperBinary, _cpuBin,
        reason: 'erzwungene CPU muss auch das CPU-Binary nehmen, nicht nur -ng');

    // --- Beide liefern ein Transkript ---
    expect(gpu.saetze, greaterThan(0));
    expect(cpu.saetze, greaterThan(0));

    // --- Und die Wahl ändert wirklich etwas ---
    expect(gpu.ms * 2, lessThan(cpu.ms),
        reason: 'wäre der GPU-Lauf nicht deutlich schneller, rechnete er in '
            'Wahrheit auch auf der CPU — dann wäre die ganze Auswahl eine '
            'Attrappe');
  },
      timeout: const Timeout(Duration(minutes: 5)),
      skip: bereit ? false : 'Modelle/Binaries fehlen (Entwickler-Cache)');
}
