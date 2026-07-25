/// EchoNote Audio-Engine — M0-Stub. Echte Aufnahme (Opus/VAD/Segmentierung/
/// Crash-Recovery) folgt in M2.
library;

import 'package:echonote_domain/echonote_domain.dart';

/// Platzhalter, damit DI/Verträge in M0 verdrahtet und getestet werden können.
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
