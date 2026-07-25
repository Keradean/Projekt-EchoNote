import 'package:echonote/di.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('DI verdrahtet alle v1-Verträge und jede Impl. antwortet', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    // Repositories (echt: Drift/In-Memory)
    final projects = c.read(projectRepositoryProvider);
    expect((await projects.all()).isOk, isTrue);
    c.read(recordingRepositoryProvider);
    c.read(segmentRepositoryProvider);
    c.read(transcriptRepositoryProvider);
    c.read(summaryRepositoryProvider);

    // ModelManager: sequenzielles Laden (nie zwei Modelle aktiv)
    final mm = c.read(modelManagerProvider);
    await mm.load(ModelKind.whisper);
    expect(mm.active, ModelKind.whisper);
    await mm.load(ModelKind.llm); // entlädt whisper implizit
    expect(mm.active, ModelKind.llm);
    await mm.unload(ModelKind.llm);
    expect(mm.active, isNull);

    // Engine-Stubs: je eine Methode aufrufen (liefert Stub-Ergebnis)
    final rc = c.read(recordingControllerProvider);
    expect(await rc.status().first, RecordingStatus.idle);

    final tx = c.read(transcriptionEngineProvider);
    expect(
      await tx.transcribe(const TranscribeRequest(segmentPath: 'x')).toList(),
      isEmpty,
    );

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
}
