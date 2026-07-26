/// Aufnahmesteuerung (M2) — erfüllt den Domain-Vertrag `RecordingController`.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:echonote_domain/echonote_domain.dart';

import 'opus_encoder.dart';
import 'pcm_source.dart';
import 'segment_writer.dart';

/// Nimmt lückenlos auf, segmentiert crash-sicher und meldet fertige Segmente.
///
/// **Kein VAD beim Aufnehmen:** Die Zeitachse muss unversehrt bleiben, damit
/// `audio_ref` und der Sprung zur Originalstelle exakt sind. Das VAD-Gating gegen
/// Whisper-Halluzinationen sitzt in M3 unmittelbar vor der Transkription.
final class AudioRecordingController implements RecordingController {
  AudioRecordingController({
    required this.audioDir,
    required this.source,
    required this.encoder,
    this.segmentRepository,
    this.recordingId,
    this.segmentDuration = const Duration(minutes: 5),
    this.fsyncInterval = const Duration(seconds: 1),
  });

  final String audioDir;
  final PcmSource source;
  final OpusEncoder encoder;
  final SegmentRepository? segmentRepository;
  final RecordingId? recordingId;
  final Duration segmentDuration;
  final Duration fsyncInterval;

  final _status = StreamController<RecordingStatus>.broadcast();
  final _segments = StreamController<SegmentInfo>.broadcast();

  SegmentWriter? _writer;
  StreamSubscription<Uint8List>? _sub;
  RecordingStatus _state = RecordingStatus.idle;
  bool _paused = false;

  /// Fertig geschriebene Segmente (auch wiederhergestellte).
  Stream<SegmentInfo> get segments => _segments.stream;

  RecordingStatus get state => _state;

  void _setState(RecordingStatus s) {
    _state = s;
    if (!_status.isClosed) _status.add(s);
  }

  @override
  Stream<RecordingStatus> status() async* {
    yield _state;
    yield* _status.stream;
  }

  /// Stellt vor dem Start liegengebliebene Segmente wieder her (Kap. 13).
  /// Liefert die wiederhergestellten Segmente und setzt die Zeitachse fort.
  Future<List<SegmentInfo>> recoverPending() async {
    _setState(RecordingStatus.recovering);
    final recovered = await RecoveryService(audioDir: audioDir, encoder: encoder)
        .recover();
    for (final s in recovered) {
      _segments.add(s);
      await _persist(s);
    }
    _setState(RecordingStatus.idle);
    return recovered;
  }

  @override
  Future<Result<void>> start(ProjectId project) async {
    if (_state == RecordingStatus.recording) return const Ok(null);
    try {
      final recovered = await recoverPending();
      final startIndex =
          recovered.isEmpty ? 1 : recovered.last.index + 1;
      final timeline = recovered.isEmpty ? 0 : recovered.last.endMs;

      final writer = SegmentWriter(
        audioDir: audioDir,
        encoder: encoder,
        segmentDuration: segmentDuration,
        fsyncInterval: fsyncInterval,
        startIndex: startIndex,
      )..timelineMs = timeline;
      await writer.open();
      _writer = writer;

      writer.segments.listen((s) {
        _segments.add(s);
        unawaited(_persist(s));
      });

      _paused = false;
      _sub = source.start().listen(
        (chunk) {
          if (_paused) return; // Pause: Daten verwerfen, Segmentgrenze sauber
          // Backpressure: Zufluss anhalten, bis der Block geschrieben ist.
          // Sonst puffert die Quelle unbegrenzt, während ein Segment encodiert.
          _sub?.pause(writer.add(chunk));
        },
        onError: (Object e) => _setState(RecordingStatus.idle),
      );
      _setState(RecordingStatus.recording);
      return const Ok(null);
    } catch (e) {
      return Err(AppError(
        code: ErrorCodes.ioError,
        userMessage: 'Aufnahme konnte nicht gestartet werden.',
        details: e,
      ));
    }
  }

  /// Pause schließt das laufende Segment sauber ab → klare Segmentgrenze.
  @override
  Future<Result<void>> pause() async {
    if (_state != RecordingStatus.recording) return const Ok(null);
    _paused = true;
    await _writer?.finalizeCurrent();
    _setState(RecordingStatus.paused);
    return const Ok(null);
  }

  @override
  Future<Result<void>> resume() async {
    if (_state != RecordingStatus.paused) return const Ok(null);
    _paused = false;
    _setState(RecordingStatus.recording);
    return const Ok(null);
  }

  @override
  Future<Result<void>> stop() async {
    if (_state == RecordingStatus.idle || _state == RecordingStatus.done) {
      return const Ok(null);
    }
    _setState(RecordingStatus.stopping);
    try {
      await _sub?.cancel();
      _sub = null;
      await source.stop();

      _setState(RecordingStatus.finalizing);
      await _writer?.close();
      _writer = null;

      _setState(RecordingStatus.done);
      return const Ok(null);
    } catch (e) {
      return Err(AppError(
        code: ErrorCodes.ioError,
        userMessage: 'Aufnahme konnte nicht sauber beendet werden.',
        details: e,
      ));
    }
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _status.close();
    await _segments.close();
  }

  Future<void> _persist(SegmentInfo s) async {
    final repo = segmentRepository;
    final rid = recordingId;
    if (repo == null || rid == null) return;
    await repo.upsert(Segment(
      id: SegmentId('${rid.value}_${s.index}'),
      recordingId: rid,
      index: s.index,
      filePath: s.opusPath,
      startMs: s.startMs,
      endMs: s.endMs,
      byteSize: s.byteSize,
      sha256: s.sha256,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.pending,
    ));
  }
}
