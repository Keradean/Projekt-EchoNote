/// Ausführung von whisper.cpp (M3).
///
/// Der Aufruf ist hinter `WhisperRunner` gekapselt: Tests können damit ohne Modell
/// und ohne Binary gegen feste JSON-Fixtures laufen; produktiv startet
/// `WhisperCliRunner` das native `whisper-cli`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';

/// Liefert die rohe JSON-Ausgabe von whisper.cpp für eine Audiodatei.
abstract interface class WhisperRunner {
  Future<Map<String, dynamic>> run({
    required String audioPath,
    required String language,
    required bool vad,
  });
}

/// Konfiguration der ASR-Guardrails (Kap. 11/12).
final class WhisperOptions {
  const WhisperOptions({
    required this.binaryPath,
    required this.modelPath,
    this.ffmpegPath = 'ffmpeg',
    this.threads = 8,
    this.noSpeechThreshold = 0.6,
    this.logprobThreshold = -1.0,
    this.entropyThreshold = 2.4,
    this.vadModelPath,
    this.maxSegmentChars = 60,
    this.accelerator = Accelerator.cpuOnly,
  });

  final String binaryPath;
  final String modelPath;

  /// Wird zum Dekodieren der Aufnahme-Segmente gebraucht — siehe [WhisperCliRunner].
  final String ffmpegPath;

  final int threads;

  /// Unterdrückt Ausgaben auf Nicht-Sprache (Anti-Halluzination).
  final double noSpeechThreshold;
  final double logprobThreshold;
  final double entropyThreshold;

  /// Optionales Silero-VAD-Modell. Fehlt es, greifen nur die Schwellen oben.
  final String? vadModelPath;

  /// Obergrenze der Satzlänge in Zeichen (0 = natürliche Whisper-Segmente).
  ///
  /// Bestimmt die **Beleg-Granularität** und zählt doppelt: für den Klick-Sprung
  /// (M4) und als Zitat-Einheit der Zusammenfassung (M6). An echtem Vorlesungs-
  /// audio gemessen (60 s, large-v3-turbo):
  ///
  /// | `-ml` | Sätze | Dauer (median) |
  /// |-------|-------|----------------|
  /// | 0     |  8    | 5,2 s          |
  /// | 60    | 13    | **2,8 s**      |
  /// | 90    |  9    | 4,5 s          |
  ///
  /// v1-Default **60**: halbiert die Sprung-Unschärfe und trennt (mit `-sow`) an
  /// Wortgrenzen sogar natürlicher als 90, wo Waisen-Fragmente entstehen.
  final int maxSegmentChars;

  /// Worauf gerechnet wird.
  ///
  /// Steuert **nur** das eine Argument `-ng`; das passende Binary wählt
  /// `WhisperRuntimeProbe`. Voreinstellung ist `cpuOnly`, damit ein Aufrufer,
  /// der sich um nichts kümmert, das FLOOR-Verhalten bekommt und nicht
  /// versehentlich eine GPU belegt.
  final Accelerator accelerator;
}

/// Produktiver Runner: startet `whisper-cli` als Subprozess (CPU-only).
///
/// **Wichtig an der Naht M2→M3:** whisper.cpp liest in diesem Build ausschließlich
/// WAV (miniaudio kann kein Opus, ffmpeg-Support ist nicht einkompiliert). Die
/// Aufnahme liefert aber Ogg/Opus-Segmente. Jedes Segment wird deshalb zuvor nach
/// **16 kHz mono s16le WAV** dekodiert — das Zielformat, das Whisper intern ohnehin
/// verlangt.
final class WhisperCliRunner implements WhisperRunner {
  const WhisperCliRunner(this.options);

  final WhisperOptions options;

  @override
  Future<Map<String, dynamic>> run({
    required String audioPath,
    required String language,
    required bool vad,
  }) async {
    final outDir = await Directory.systemTemp.createTemp('echonote_asr_');
    final outBase = '${outDir.path}/out';
    final wavPath = '${outDir.path}/in.wav';
    try {
      final decoded = await Process.run(options.ffmpegPath, [
        '-hide_banner', '-loglevel', 'error', '-y',
        '-i', audioPath,
        '-ar', '16000', '-ac', '1', '-c:a', 'pcm_s16le',
        wavPath,
      ]);
      if (decoded.exitCode != 0) {
        throw ProcessException(
            options.ffmpegPath, [audioPath], '${decoded.stderr}', decoded.exitCode);
      }

      final args = buildWhisperArgs(
        options: options,
        wavPath: wavPath,
        outBase: outBase,
        language: language,
        vad: vad,
      );
      final r = await Process.run(options.binaryPath, args);
      if (r.exitCode != 0) {
        throw ProcessException(
            options.binaryPath, args, '${r.stderr}', r.exitCode);
      }
      final jsonFile = File('$outBase.json');
      if (!jsonFile.existsSync()) {
        throw const FileSystemException('whisper lieferte keine JSON-Ausgabe');
      }
      return jsonDecode(await jsonFile.readAsString()) as Map<String, dynamic>;
    } finally {
      await outDir.delete(recursive: true).catchError((_) => outDir);
    }
  }
}

/// Baut die Argumentliste für `whisper-cli`.
///
/// **Als freie Funktion, damit sie prüfbar ist.** In dieser Liste stecken die
/// Anti-Halluzinations-Schwellen (`-nth`, `-lpt`, `-et`), die Beleg-Granularität
/// (`-ml`/`-sow`) und seit der GPU-Sondierung auch die Zusage „rechnet wirklich
/// auf der CPU" (`-ng`). Wer sie nur im Subprozessaufruf zusammensetzt, kann
/// keine davon prüfen, ohne ein echtes Modell zu laden.
List<String> buildWhisperArgs({
  required WhisperOptions options,
  required String wavPath,
  required String outBase,
  required String language,
  required bool vad,
}) =>
    <String>[
      '-m', options.modelPath,
      '-f', wavPath,
      '-l', language,
      '-t', '${options.threads}',
      '-ojf', // JSON inkl. Token-Wahrscheinlichkeiten
      '-of', outBase,
      '-nth', '${options.noSpeechThreshold}',
      '-lpt', '${options.logprobThreshold}',
      '-et', '${options.entropyThreshold}',
      if (options.maxSegmentChars > 0) ...[
        '-ml', '${options.maxSegmentChars}',
        '-sow', // an Wortgrenzen trennen, nicht mitten im Wort
      ],
      if (vad && options.vadModelPath != null) ...[
        '--vad',
        '-vm', options.vadModelPath!,
      ],
      // Ausdrückliches Abschalten statt bloßem Nichtstun: Ein Binary MIT
      // GPU-Backend nimmt die GPU von selbst, `use gpu` steht per
      // Voreinstellung auf 1. Ohne dieses Flag wäre „CPU-only" eine Hoffnung
      // und keine Zusage — und FLOOR-Messungen liefen still auf der GPU.
      if (options.accelerator == Accelerator.cpuOnly) '-ng',
    ];
