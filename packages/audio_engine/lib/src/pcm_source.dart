/// PCM-Quellen für die Aufnahme (M2).
///
/// Die Aufnahme arbeitet intern durchgehend mit **rohem PCM s16le, 16 kHz, mono**
/// (= 32000 Bytes/s). Das ist zugleich das Whisper-Eingabeformat (Kap. B-2/B-3).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// Konstanten des v1-Aufnahmeformats.
abstract final class PcmFormat {
  static const sampleRate = 16000;
  static const channels = 1;
  static const bytesPerSample = 2; // s16le
  static const bytesPerSecond = sampleRate * channels * bytesPerSample; // 32000

  static int bytesForMs(int ms) => (bytesPerSecond * ms) ~/ 1000;
  static int msForBytes(int bytes) => (bytes * 1000) ~/ bytesPerSecond;
}

/// Liefert einen kontinuierlichen PCM-Strom. Implementierungen: echtes Mikrofon
/// (ffmpeg) oder eine deterministische Testquelle.
abstract interface class PcmSource {
  Stream<Uint8List> start();
  Future<void> stop();
}

/// Mikrofonaufnahme über ffmpeg (PulseAudio/PipeWire) → rohes s16le auf stdout.
final class FfmpegPcmSource implements PcmSource {
  FfmpegPcmSource({this.device = 'default', this.ffmpegPath = 'ffmpeg'});

  final String device;
  final String ffmpegPath;
  Process? _process;

  @override
  Stream<Uint8List> start() async* {
    final p = await Process.start(ffmpegPath, [
      '-hide_banner', '-loglevel', 'error',
      '-f', 'pulse', '-i', device,
      '-ar', '${PcmFormat.sampleRate}',
      '-ac', '${PcmFormat.channels}',
      '-f', 's16le', // rohes PCM
      '-', // stdout
    ]);
    _process = p;
    unawaited(p.stderr.drain<void>());
    yield* p.stdout.map(Uint8List.fromList);
  }

  @override
  Future<void> stop() async {
    final p = _process;
    _process = null;
    if (p == null) return;
    p.kill(ProcessSignal.sigterm);
    await p.exitCode;
  }
}

/// Deterministische, echtzeit-getaktete Testquelle (kein Mikrofon nötig).
///
/// Erzeugt `chunkMs` große Blöcke im realen Takt — dadurch ist der Kill-Test
/// aussagekräftig (die Datenmenge entspricht der verstrichenen Zeit).
final class FakePcmSource implements PcmSource {
  FakePcmSource({this.chunkMs = 100, this.realtime = true});

  final int chunkMs;
  final bool realtime;
  bool _stopped = false;

  @override
  Stream<Uint8List> start() async* {
    final chunk = Uint8List(PcmFormat.bytesForMs(chunkMs));
    var counter = 0;
    while (!_stopped) {
      // Erkennbares Muster statt Stille: fortlaufender Zähler je Block.
      for (var i = 0; i < chunk.length; i += 2) {
        chunk[i] = counter & 0xFF;
        chunk[i + 1] = (counter >> 8) & 0xFF;
      }
      counter++;
      yield Uint8List.fromList(chunk);
      if (realtime) await Future<void>.delayed(Duration(milliseconds: chunkMs));
    }
  }

  @override
  Future<void> stop() async => _stopped = true;
}
