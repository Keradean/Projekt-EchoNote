import 'dart:io';

import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;

  /// Container mit Speicherort im Temp-Verzeichnis — der Test darf niemals in
  /// das echte Projektverzeichnis des Nutzers schreiben.
  ProviderContainer makeContainer() => ProviderContainer(overrides: [
        configProvider.overrideWithValue(EchoNoteConfig(
          storageDir: tmp.path,
          whisperBinary: '/nonexistent/whisper-cli',
          whisperModel: '/nonexistent/model.bin',
          vadModel: '/nonexistent/vad.bin',
          llamaBinary: '/nonexistent/llama-cli',
          llmModel: '/nonexistent/llm.gguf',
        )),
      ]);

  setUp(() => tmp = Directory.systemTemp.createTempSync('echonote_di_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('DI verdrahtet alle v1-Verträge und jede Impl. antwortet', () async {
    final c = makeContainer();
    addTearDown(c.dispose);

    // Repositories (echt: Drift auf Datei-DB im Temp-Verzeichnis)
    final projects = c.read(projectRepositoryProvider);
    expect((await projects.all()).isOk, isTrue);
    c.read(recordingRepositoryProvider);
    c.read(segmentRepositoryProvider);
    c.read(transcriptRepositoryProvider);
    c.read(summaryRepositoryProvider);

    // Aufnahme (M2) und Transkription (M3) sind echte Implementierungen
    // Aufnahmesteuerung hängt seit M8 an einer konkreten Aufnahme: Ohne die ID
    // schriebe die Engine Dateien, ohne die Segmente zu persistieren.
    final controller =
        c.read(recordingControllerProvider(const RecordingId('rec-test')));
    expect(controller, isA<RecordingController>());
    expect(controller.recordingId, const RecordingId('rec-test'));
    expect(controller.audioDir, endsWith('/audio/rec-test'),
        reason: 'eigener Ordner je Aufnahme — sonst überschreibt die zweite '
            'Aufnahme part_0001.opus der ersten');
    expect(c.read(transcriptionEngineProvider), isA<TranscriptionEngine>());
    expect(c.read(transcriptionQueueProvider), isNotNull);

    // ModelManager: sequenzielles Laden (nie zwei Modelle aktiv)
    final mm = c.read(modelManagerProvider);
    await mm.load(ModelKind.whisper);
    expect(mm.active, ModelKind.whisper);
    await mm.load(ModelKind.llm); // entlädt whisper implizit
    expect(mm.active, ModelKind.llm);
    await mm.unload(ModelKind.llm);
    expect(mm.active, isNull);

    // Noch nicht gebaute Module antworten als Stub mit klarem Fehler
    final se = c.read(summaryEngineProvider);
    expect(
      (await se.summarize(
              const SummarizeRequest(recordingId: RecordingId('r'))))
          .isErr,
      isTrue,
    );
    final ex = c.read(exporterProvider);
    expect((await ex.exportMarkdown(const ProjectId('p'))).isErr, isTrue);
  });

  test('Transkriptionslauf hält die Modell-Sperre und gibt sie wieder frei',
      () async {
    final c = makeContainer();
    addTearDown(c.dispose);

    // Ohne Segmente in der DB läuft der Durchlauf leer durch — geprüft wird,
    // dass die Verdrahtung greift und die Sperre danach frei ist.
    final run = c.read(runTranscriptionProvider);
    final result = (await run()).valueOrNull!;

    expect(result.transcribed, 0);
    expect(result.reclaimed, 0);
    expect(c.read(modelManagerProvider).active, isNull,
        reason: 'nach dem Lauf muss ein LLM-Load wieder erlaubt sein');
  });

  test('Speicherort bestimmt DB- und Audiopfad', () {
    final c = makeContainer();
    addTearDown(c.dispose);
    final config = c.read(configProvider);

    expect(config.databasePath, '${tmp.path}/echonote.sqlite');
    expect(config.audioDir, '${tmp.path}/audio');
    expect(config.whisperReady, isFalse, reason: 'Pfade sind bewusst ungültig');
  });
}
