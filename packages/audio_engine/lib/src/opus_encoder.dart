/// Opus-Encoding der fertigen PCM-Scratch-Dateien (M2).
library;

import 'dart:io';

import 'pcm_source.dart';

/// Wandelt eine rohe PCM-Datei in ein Opus-Segment. Austauschbar (Test-Fake).
abstract interface class OpusEncoder {
  Future<void> encode({required String pcmPath, required String opusPath});
}

/// v1-Encoder: ffmpeg + libopus, 16 kHz mono, VBR ~24 kbps (Kap. B-2).
final class FfmpegOpusEncoder implements OpusEncoder {
  const FfmpegOpusEncoder({this.ffmpegPath = 'ffmpeg', this.bitrate = '24k'});

  final String ffmpegPath;
  final String bitrate;

  @override
  Future<void> encode({
    required String pcmPath,
    required String opusPath,
  }) async {
    final r = await Process.run(ffmpegPath, [
      '-hide_banner', '-loglevel', 'error', '-y',
      '-f', 's16le',
      '-ar', '${PcmFormat.sampleRate}',
      '-ac', '${PcmFormat.channels}',
      '-i', pcmPath,
      '-c:a', 'libopus',
      '-b:a', bitrate,
      '-application', 'voip',
      opusPath,
    ]);
    if (r.exitCode != 0) {
      throw ProcessException(ffmpegPath, const [], '${r.stderr}', r.exitCode);
    }
    // Encodiertes Segment dauerhaft auf Platte festschreiben.
    final f = await File(opusPath).open(mode: FileMode.append);
    try {
      await f.flush();
    } finally {
      await f.close();
    }
  }
}
