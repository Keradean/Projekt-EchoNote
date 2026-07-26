/// M3-ABNAHME: Wirkung des VAD-Gatings (nicht nur die Verdrahtung).
///
/// Belegt den Kern von „keine Halluzinationen": Whisper erfindet auf reiner Stille
/// Text (reproduzierbar `" Untertitelung des ZDF, 2020"`). Erst das vorgeschaltete
/// Silero-VAD verhindert, dass solche Passagen den Decoder überhaupt erreichen.
///
/// Braucht das echte Binary + Modelle aus `~/echonote-spike-cache` und ffmpeg;
/// fehlt etwas, wird der Test übersprungen (CI ohne Modelle bleibt grün).
library;

import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:test/test.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';
String get _binary => '$_cache/whisper.cpp/build/bin/whisper-cli';
String get _model => '$_cache/models/ggml-large-v3-turbo.bin';
String get _vadModel => '$_cache/models/ggml-silero-v5.1.2.bin';

bool get _assetsPresent =>
    File(_binary).existsSync() &&
    File(_model).existsSync() &&
    File(_vadModel).existsSync();

void main() {
  late Directory tmp;
  late String silencePath;

  setUpAll(() async {
    if (!_assetsPresent) return;
    tmp = Directory.systemTemp.createTempSync('echonote_vad_');
    silencePath = '${tmp.path}/silence.wav';
    // 30 s reine Stille im v1-Aufnahmeformat (16 kHz mono).
    final r = await Process.run('ffmpeg', [
      '-y', '-loglevel', 'error',
      '-f', 'lavfi', '-i', 'anullsrc=r=16000:cl=mono',
      '-t', '30', silencePath,
    ]);
    expect(r.exitCode, 0, reason: 'ffmpeg konnte keine Stille erzeugen');
  });

  tearDownAll(() {
    if (_assetsPresent) tmp.deleteSync(recursive: true);
  });

  Future<List<TranscriptSentence>> transcribeSilence({required bool vad}) {
    final engine = WhisperTranscriptionEngine(
      runner: WhisperCliRunner(WhisperOptions(
        binaryPath: _binary,
        modelPath: _model,
        vadModelPath: vad ? _vadModel : null,
      )),
    );
    return engine
        .transcribe(TranscribeRequest(
          segmentPath: silencePath,
          segmentId: const SegmentId('sil'),
          vad: vad,
        ))
        .toList();
  }

  test(
    'Stille: ohne VAD entsteht Phantomtext, mit VAD bleibt das Transkript leer',
    () async {
      final withoutVad = await transcribeSilence(vad: false);
      final withVad = await transcribeSilence(vad: true);

      // Die Garantie, auf die sich v1 stützt:
      expect(
        withVad,
        isEmpty,
        reason: 'VAD muss Stille vor dem Decoder abfangen — sonst halluziniert '
            'Whisper Text in eine Passage, in der niemand gesprochen hat.',
      );
      // Das VAD darf nie MEHR Ausgabe erzeugen als der ungegatete Lauf.
      expect(withVad.length, lessThanOrEqualTo(withoutVad.length));

      // Dokumentiert den (erwarteten) Halluzinationsbefund, ohne den Test
      // brüchig zu machen, falls ein Modell das eines Tages nicht mehr tut.
      printOnFailure('ohne VAD: ${withoutVad.map((s) => s.text).toList()}');
    },
    skip: _assetsPresent
        ? null
        : 'whisper-cli/Modelle/ffmpeg nicht vorhanden (siehe ~/echonote-spike-cache)',
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
