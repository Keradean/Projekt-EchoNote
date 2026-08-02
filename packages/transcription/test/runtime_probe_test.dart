/// Auswahl des Whisper-Binaries — der Punkt, an dem das FLOOR-Versprechen
/// bricht, wenn er falsch ist.
///
/// Die Zusage lautet: Eine Maschine ohne NVIDIA bekommt **nie** das
/// CUDA-Binary. Sie ist nicht kosmetisch — ein CUDA-Binary startet dort gar
/// nicht (Linker-Fehler vor der ersten Codezeile, gemessen in
/// `docs/architecture/GPU-TRANSKRIPTION.md` 3.3). Falsch gewählt heißt deshalb
/// nicht „langsamer", sondern „transkribiert überhaupt nicht".
///
/// Genau deshalb ist die Startprüfung injizierbar: Auf der Entwicklermaschine
/// mit funktionierender 4080 wäre der FLOOR-Fall sonst nicht prüfbar — man
/// könnte die Zusage nur behaupten.
library;

import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  late String cpu;
  late String cuda;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('echonote_probe_');
    cpu = '${tmp.path}/whisper-cli';
    cuda = '${tmp.path}/whisper-cli-cuda';
    File(cpu).writeAsStringSync('#!/bin/sh\nexit 0\n');
    File(cuda).writeAsStringSync('#!/bin/sh\nexit 0\n');
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  group('Maschine OHNE nutzbares CUDA', () {
    test('CUDA-Binary startet nicht → CPU-Binary, cpuOnly', () {
      // Der FLOOR-Fall: Das Binary liegt da, aber die CUDA-Laufzeit fehlt.
      final profil = WhisperRuntimeProbe(
        cpuBinary: cpu,
        cudaBinary: cuda,
        startCheck: (_) => false,
      ).choose();

      expect(profil.whisperBinary, cpu,
          reason: 'ein nicht startfähiges Binary darf NIE gewählt werden — '
              'sonst transkribiert die App auf dieser Maschine gar nicht');
      expect(profil.accelerator, Accelerator.cpuOnly);
      expect(profil.usesGpu, isFalse);
      expect(profil.reason, contains('CUDA-Laufzeit fehlt'));
    });

    test('CUDA-Binary gar nicht vorhanden → CPU-Binary', () {
      File(cuda).deleteSync();
      final profil = WhisperRuntimeProbe(
        cpuBinary: cpu,
        cudaBinary: cuda,
        startCheck: (_) => fail('darf nicht gestartet werden, es fehlt ja'),
      ).choose();

      expect(profil.whisperBinary, cpu);
      expect(profil.accelerator, Accelerator.cpuOnly);
      expect(profil.reason, contains('nicht gefunden'));
    });

    test('CPU-only-Auslieferung (kein CUDA-Binary konfiguriert)', () {
      for (final ohne in [null, '']) {
        final profil =
            WhisperRuntimeProbe(cpuBinary: cpu, cudaBinary: ohne).choose();
        expect(profil.whisperBinary, cpu);
        expect(profil.accelerator, Accelerator.cpuOnly);
      }
    });
  });

  group('Maschine MIT nutzbarem CUDA', () {
    test('startfähiges CUDA-Binary wird gewählt', () {
      final profil = WhisperRuntimeProbe(
        cpuBinary: cpu,
        cudaBinary: cuda,
        startCheck: (_) => true,
      ).choose();

      expect(profil.whisperBinary, cuda);
      expect(profil.accelerator, Accelerator.cuda);
      expect(profil.usesGpu, isTrue);
      expect(profil.label, 'GPU (CUDA)');
    });

    test('geprüft wird das CUDA-Binary, nicht irgendeines', () {
      final gefragt = <String>[];
      WhisperRuntimeProbe(
        cpuBinary: cpu,
        cudaBinary: cuda,
        startCheck: (b) {
          gefragt.add(b);
          return true;
        },
      ).choose();
      expect(gefragt, [cuda]);
    });

    test('forceCpu schlägt eine vorhandene GPU', () {
      // Der Testschalter für ehrliche FLOOR-Messungen.
      final profil = WhisperRuntimeProbe(
        cpuBinary: cpu,
        cudaBinary: cuda,
        forceCpu: true,
        startCheck: (_) => fail('bei erzwungener CPU wird nicht geprüft'),
      ).choose();

      expect(profil.whisperBinary, cpu);
      expect(profil.accelerator, Accelerator.cpuOnly);
      expect(profil.reason, contains('erzwungen'));
    });
  });

  group('Argumente aus dem Profil', () {
    List<String> args(Accelerator a) => buildWhisperArgs(
          options: WhisperOptions(
            binaryPath: 'x',
            modelPath: 'm',
            accelerator: a,
            vadModelPath: 'v',
          ),
          wavPath: 'in.wav',
          outBase: 'out',
          language: 'de',
          vad: true,
        );

    test('cpuOnly erzeugt -ng, cuda nicht', () {
      expect(args(Accelerator.cpuOnly), contains('-ng'),
          reason: 'ohne -ng nimmt ein CUDA-Binary die GPU von selbst — die '
              'FLOOR-Zusicherung wäre dann unmessbar');
      expect(args(Accelerator.cuda), isNot(contains('-ng')));
    });

    test('der Beschleuniger ändert NICHTS an den Guardrails', () {
      // Die Schwellen gegen Halluzination und die Beleg-Granularität dürfen
      // zwischen CPU und GPU nicht auseinanderlaufen.
      final cpu = args(Accelerator.cpuOnly)..remove('-ng');
      expect(cpu, args(Accelerator.cuda));
      for (final flag in const ['-nth', '-lpt', '-et', '-ml', '-sow', '--vad']) {
        expect(args(Accelerator.cuda), contains(flag), reason: flag);
      }
    });

    test('Voreinstellung ist CPU', () {
      expect(const WhisperOptions(binaryPath: 'x', modelPath: 'm').accelerator,
          Accelerator.cpuOnly,
          reason: 'wer sich um nichts kümmert, bekommt FLOOR-Verhalten');
    });
  });

  group('echte Startprüfung', () {
    test('nicht vorhandenes Binary ist nicht startfähig', () {
      expect(defaultStartCheck('${tmp.path}/gibt-es-nicht'), isFalse);
    });

    test('ein Binary, das mit Fehler endet, gilt als nicht startfähig', () {
      final kaputt = '${tmp.path}/kaputt';
      File(kaputt).writeAsStringSync('#!/bin/sh\nexit 127\n');
      Process.runSync('chmod', ['+x', kaputt]);
      expect(defaultStartCheck(kaputt), isFalse);
    });

    test('ein startfähiges Binary wird erkannt', () {
      final gut = '${tmp.path}/gut';
      File(gut).writeAsStringSync('#!/bin/sh\nexit 0\n');
      Process.runSync('chmod', ['+x', gut]);
      expect(defaultStartCheck(gut), isTrue);
    });
  });
}
