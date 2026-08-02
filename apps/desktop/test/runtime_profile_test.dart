/// REAL: Wählt die App auf **dieser** Maschine das richtige Whisper-Binary?
///
/// Kein Fake und keine Attrappe: Es werden die echten Binaries aus dem
/// Entwickler-Cache geprüft, mit der echten Erkennung und der echten
/// DI-Verdrahtung. Genau das ist die Zusage, die auf einer FLOOR-Maschine über
/// „transkribiert" und „startet nicht einmal" entscheidet.
///
/// Der Lauf überspringt sich selbst, wenn die Binaries fehlen — er soll auf
/// einer Maschine ohne Entwickler-Cache nicht rot werden, sondern schweigen.
library;

import 'dart:io';

import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';
String get _cpuBin => '$_cache/whisper.cpp/build/bin/whisper-cli';
String get _cudaBin => '$_cache/whisper.cpp/build-cuda/bin/whisper-cli';

EchoNoteConfig _config({required String cuda, required String storage}) =>
    EchoNoteConfig(
      storageDir: storage,
      whisperBinary: _cpuBin,
      whisperCudaBinary: cuda,
      whisperModel: '$_cache/models/ggml-large-v3-turbo.bin',
      vadModel: '$_cache/models/ggml-silero-v5.1.2.bin',
      llamaBinary: '',
      llmModel: '',
    );

void main() {
  final habenCpu = File(_cpuBin).existsSync();
  final habenCuda = File(_cudaBin).existsSync();

  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('echonote_rt_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  ProviderContainer container(EchoNoteConfig config) {
    final c = ProviderContainer(
        overrides: [configProvider.overrideWithValue(config)]);
    addTearDown(c.dispose);
    return c;
  }

  test('REAL: auf dieser Maschine wird das CUDA-Binary gewählt', () {
    final profil = container(_config(cuda: _cudaBin, storage: tmp.path))
        .read(runtimeProfileProvider);

    // ignore: avoid_print
    print('GEWÄHLT: ${profil.label} — ${profil.reason}\n'
        '  Binary: ${profil.whisperBinary}');

    expect(profil.accelerator, Accelerator.cuda);
    expect(profil.whisperBinary, _cudaBin);
    expect(profil.usesGpu, isTrue);
  },
      skip: habenCpu && habenCuda
          ? false
          : 'Whisper-Binaries fehlen (Entwickler-Cache)');

  test('REAL: fehlt das CUDA-Binary, fällt die Wahl auf CPU', () {
    final profil =
        container(_config(cuda: '$_cache/gibt-es-nicht', storage: tmp.path))
            .read(runtimeProfileProvider);

    expect(profil.accelerator, Accelerator.cpuOnly);
    expect(profil.whisperBinary, _cpuBin);
  }, skip: habenCpu ? false : 'CPU-Binary fehlt');

  test('REAL: der Runner bekommt Binary UND Beschleuniger aus dem Profil', () {
    final c = container(_config(cuda: _cudaBin, storage: tmp.path));
    final runner = c.read(whisperRunnerProvider) as WhisperCliRunner;
    final profil = c.read(runtimeProfileProvider);

    expect(runner.options.binaryPath, profil.whisperBinary,
        reason: 'sonst liefe die Erkennung ins Leere');
    expect(runner.options.accelerator, profil.accelerator);

    // Und die daraus gebauten Argumente passen dazu.
    final args = buildWhisperArgs(
      options: runner.options,
      wavPath: 'in.wav',
      outBase: 'out',
      language: 'de',
      vad: true,
    );
    expect(args.contains('-ng'), profil.accelerator == Accelerator.cpuOnly);
  },
      skip: habenCpu && habenCuda
          ? false
          : 'Whisper-Binaries fehlen (Entwickler-Cache)');

  test('FLOOR-SIMULATION: kein startfähiges CUDA → niemals das CUDA-Binary',
      () {
    // Die Maschine ohne NVIDIA, nachgestellt über die Startprüfung. Auf dieser
    // Maschine mit funktionierender 4080 ist das der einzige Weg, den Fall
    // überhaupt zu prüfen — und er ist der wichtigste von allen.
    final profil = WhisperRuntimeProbe(
      cpuBinary: _cpuBin,
      cudaBinary: _cudaBin,
      startCheck: (_) => false,
    ).choose();

    expect(profil.whisperBinary, _cpuBin);
    expect(profil.accelerator, Accelerator.cpuOnly);
  }, skip: habenCpu ? false : 'CPU-Binary fehlt');
}
