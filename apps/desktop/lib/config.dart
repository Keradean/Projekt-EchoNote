/// Laufzeit-Konfiguration (Pfade zu Runtimes/Modellen, Speicherort).
///
/// v1-Provisorium: Die Runtimes/Modelle liegen noch im Entwickler-Cache
/// (`~/echonote-spike-cache`). Bundling/Download-Verwaltung ist ein späteres
/// Packaging-Thema; überschreibbar per Umgebungsvariable.
library;

import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';

final class EchoNoteConfig {
  const EchoNoteConfig({
    required this.storageDir,
    required this.whisperBinary,
    required this.whisperModel,
    required this.vadModel,
    required this.llamaBinary,
    required this.llmModel,
  });

  factory EchoNoteConfig.fromEnvironment() {
    final env = Platform.environment;
    final home = env['HOME'] ?? '';
    final cache = env['ECHONOTE_MODEL_DIR'] ?? '$home/echonote-spike-cache';
    final storage = env['ECHONOTE_STORAGE_DIR'] ?? '$home/EchoNote';

    return EchoNoteConfig(
      storageDir: storage,
      whisperBinary: '$cache/whisper.cpp/build/bin/whisper-cli',
      whisperModel: '$cache/models/ggml-large-v3-turbo.bin',
      vadModel: '$cache/models/ggml-silero-v5.1.2.bin',
      llamaBinary: '$cache/llama.cpp/build/bin/llama-cli',
      llmModel: '$cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf',
    );
  }

  /// Vom Nutzer gewählter Speicherort (Projekte, Audio, Datenbank).
  final String storageDir;

  final String whisperBinary;
  final String whisperModel;

  /// Silero-VAD — ohne dieses Modell greifen nur die Whisper-Schwellen, und
  /// Stille-Passagen können weiterhin Phantomtext erzeugen.
  final String vadModel;

  final String llamaBinary;
  final String llmModel;

  String get databasePath => '$storageDir/echonote.sqlite';

  /// Wurzel aller Aufnahmeordner. Enthält **je Aufnahme einen Unterordner**.
  String get audioDir => '$storageDir/audio';

  /// Ordner **einer** Aufnahme.
  ///
  /// Ein gemeinsamer Ordner für alle Aufnahmen wäre Datenverlust mit Ansage:
  /// Die Segmentnummerierung beginnt je Aufnahme bei 1, die zweite Aufnahme
  /// überschriebe also `part_0001.opus` der ersten. In M2 fiel das nie auf,
  /// weil dort immer ein frischer Ordner benutzt wurde — sichtbar wird es erst,
  /// wenn man zweimal hintereinander aufnimmt.
  String audioDirFor(RecordingId recording) =>
      '$audioDir/${recording.value}';

  /// Zielordner für Exporte. Bewusst **neben** den Daten und nicht darin: Ein
  /// Export ist ein Artefakt des Nutzers und überlebt das Löschen des Projekts.
  String get exportDir => '$storageDir/export';

  bool get vadModelPresent => File(vadModel).existsSync();
  bool get whisperReady =>
      File(whisperBinary).existsSync() && File(whisperModel).existsSync();
}
