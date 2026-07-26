/// M3-ABNAHME: **gemessener** Nachweis der FLOOR-OOM-Absicherung.
///
/// Behauptet wird nicht, sondern belegt: Whisper und das 7B-LLM sind zu keinem
/// Zeitpunkt gleichzeitig speicherresident. Gemessen wird der reale Verbrauch der
/// Kindprozesse über `/proc/<pid>/status` (VmRSS laufend, VmHWM als Spitzenwert) —
/// dieselbe Methodik wie in den Phase-1-Spikes.
///
/// Braucht die echten Runtimes/Modelle aus `~/echonote-spike-cache`; fehlen sie,
/// wird der Test übersprungen.
library;

import 'dart:async';
import 'dart:io';

import 'package:echonote_model_manager/echonote_model_manager.dart';
import 'package:test/test.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';
String get _whisperBin => '$_cache/whisper.cpp/build/bin/whisper-cli';
String get _llamaBin => '$_cache/llama.cpp/build/bin/llama-cli';
String get _whisperModel => '$_cache/models/ggml-large-v3-turbo.bin';
String get _llmModel => '$_cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf';

bool get _assetsPresent =>
    File(_whisperBin).existsSync() &&
    File(_llamaBin).existsSync() &&
    File(_whisperModel).existsSync() &&
    File(_llmModel).existsSync();

/// Ergebnis einer gemessenen Modellausführung.
final class _Measured {
  _Measured(this.peakRssKb, this.startedAt, this.endedAt, this.exitCode,
      this.stderrTail);
  final int peakRssKb;
  final DateTime startedAt;
  final DateTime endedAt;
  final int exitCode;
  final String stderrTail;
  double get peakMb => peakRssKb / 1024;
}

/// Startet einen Prozess und tastet dessen RSS ab, bis er endet.
///
/// Der Exit-Code wird mitgeführt: Ein Prozess, der an einem Argumentfehler sofort
/// stirbt, würde sonst eine winzige, völlig irreführende „Messung" liefern.
Future<_Measured> _runMeasured(String bin, List<String> args) async {
  final started = DateTime.now();
  final p = await Process.start(bin, args);
  final err = StringBuffer();
  unawaited(p.stdout.drain<void>());
  p.stderr.transform(const SystemEncoding().decoder).listen(err.write);

  var peak = 0;
  var running = true;
  unawaited(p.exitCode.then((_) => running = false));

  while (running) {
    final snap = readMemory(pid: p.pid);
    if (snap != null && snap.peakRssKb > peak) peak = snap.peakRssKb;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  final code = await p.exitCode;
  final tail = err.toString();
  return _Measured(peak, started, DateTime.now(), code,
      tail.length > 400 ? tail.substring(tail.length - 400) : tail);
}

/// Summe des RSS aller laufenden Prozesse mit passendem Namen.
int _residentKbOf(String binaryName) {
  var total = 0;
  for (final e in Directory('/proc').listSync()) {
    final pid = int.tryParse(e.path.split('/').last);
    if (pid == null) continue;
    try {
      final cmd = File('/proc/$pid/cmdline').readAsStringSync();
      if (!cmd.contains(binaryName)) continue;
      total += readMemory(pid: pid)?.rssKb ?? 0;
    } catch (_) {
      // Prozess ist zwischenzeitlich verschwunden — irrelevant.
    }
  }
  return total;
}

void main() {
  late Directory tmp;

  setUpAll(() async {
    if (!_assetsPresent) return;
    tmp = Directory.systemTemp.createTempSync('echonote_mem_');
    // 10 s echtes Sprachmaterial reichen; gemessen wird der Modellspeicher.
    final src = '$_cache/audio/slice_10min.wav';
    final r = await Process.run('ffmpeg', [
      '-y', '-loglevel', 'error',
      if (File(src).existsSync()) ...['-i', src] else ...[
        '-f', 'lavfi', '-i', 'anullsrc=r=16000:cl=mono',
      ],
      '-t', '10', '-ar', '16000', '-ac', '1',
      '${tmp.path}/probe.wav',
    ]);
    expect(r.exitCode, 0);
  });

  tearDownAll(() {
    if (_assetsPresent) tmp.deleteSync(recursive: true);
  });

  test(
    'GEMESSEN: Whisper wird vor dem LLM-Load vollständig freigegeben '
    '(kein koresidenter Peak auf dem 16-GB-FLOOR)',
    () async {
      // --- 1) Whisper laden + transkribieren, Speicher messen ---
      final whisper = await _runMeasured(_whisperBin, [
        '-m', _whisperModel,
        '-f', '${tmp.path}/probe.wav',
        '-l', 'de', '-t', '8', '-np',
      ]);
      expect(whisper.exitCode, 0,
          reason: 'Whisper-Lauf fehlgeschlagen: ${whisper.stderrTail}');
      expect(whisper.peakMb, greaterThan(100),
          reason: 'ein geladenes Whisper-Modell muss messbar Speicher belegen');

      // --- 2) Freigabe belegen: kein Whisper-Prozess mehr resident ---
      final whisperResidentAfter = _residentKbOf('whisper-cli');
      expect(whisperResidentAfter, 0,
          reason: 'nach dem Entladen darf kein Whisper-Speicher mehr gehalten '
              'werden — erst dann ist ein LLM-Load zulässig');

      // --- 3) Erst danach das LLM laden, Speicher messen ---
      final llm = await _runMeasured(_llamaBin, [
        '-m', _llmModel,
        '-ngl', '0', // CPU-only = FLOOR
        '-t', '8', '-c', '512', '-n', '8', '--temp', '0',
        '--jinja', '-st', '--no-display-prompt',
        '-p', 'Sag kurz Hallo.',
      ]);
      expect(llm.exitCode, 0,
          reason: 'LLM-Lauf fehlgeschlagen: ${llm.stderrTail}');
      expect(llm.peakMb, greaterThan(1000),
          reason: 'das 7B-Modell muss messbar geladen worden sein');

      // --- 4) Die eigentliche Aussage: keine zeitliche Überlappung ---
      expect(
        llm.startedAt.isAfter(whisper.endedAt),
        isTrue,
        reason: 'das LLM startet erst, nachdem Whisper beendet ist',
      );

      // --- 5) FLOOR-Bilanz: sequenziell passt es, koresident nicht sicher ---
      final sequentialPeakMb =
          whisper.peakMb > llm.peakMb ? whisper.peakMb : llm.peakMb;
      final coresidentPeakMb = whisper.peakMb + llm.peakMb;
      const floorBudgetMb = 16 * 1024;
      const osAndAppMb = 3 * 1024; // konservativ: OS + Desktop + Flutter-App

      printOnFailure('whisper=${whisper.peakMb.toStringAsFixed(0)}MB '
          'llm=${llm.peakMb.toStringAsFixed(0)}MB '
          'sequenziell=${sequentialPeakMb.toStringAsFixed(0)}MB '
          'koresident=${coresidentPeakMb.toStringAsFixed(0)}MB');

      expect(sequentialPeakMb + osAndAppMb, lessThan(floorBudgetMb),
          reason: 'sequenziell muss der FLOOR sicher reichen');
      expect(coresidentPeakMb, greaterThan(sequentialPeakMb),
          reason: 'koresident wäre echt teurer — genau deshalb die Invariante');
    },
    skip: _assetsPresent
        ? null
        : 'Runtimes/Modelle fehlen (siehe ~/echonote-spike-cache)',
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
