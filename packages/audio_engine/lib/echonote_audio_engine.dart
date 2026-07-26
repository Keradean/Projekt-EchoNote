/// EchoNote Audio-Engine (M2): crash-sichere, segmentierte Opus-Aufnahme.
///
/// Siehe `docs/architecture/03-komponentenuebersicht.md` und `13-fehlerbehandlung.md`.
library;

export 'src/opus_encoder.dart';
export 'src/pcm_source.dart';
export 'src/recording_controller.dart';
export 'src/segment_writer.dart';

import 'package:echonote_domain/echonote_domain.dart';

/// Platzhalter aus M0 — bleibt für Tests/DI-Fallback erhalten.
final class StubRecordingController implements RecordingController {
  const StubRecordingController();

  @override
  Future<Result<void>> start(ProjectId project) async => const Ok(null);

  @override
  Future<Result<void>> pause() async => const Ok(null);

  @override
  Future<Result<void>> resume() async => const Ok(null);

  @override
  Future<Result<void>> stop() async => const Ok(null);

  @override
  Stream<RecordingStatus> status() => Stream.value(RecordingStatus.idle);
}
