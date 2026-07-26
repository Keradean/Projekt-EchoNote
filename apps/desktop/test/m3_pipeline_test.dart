/// M3-ABNAHME: der **zusammengesetzte Real-Pfad**, einmal am Stück.
///
/// Kein Mock, kein Fake: echtes Audio → **M2-SegmentWriter** (Opus, fsync,
/// finalisiert) → DB-Eintrag → **Queue** → **ModelManager** (Sperre) → **echtes
/// whisper.cpp** → persistierte Sätze → FTS-Suche.
///
/// Diese Naht ist der Ort, an dem die Einzelteile trotz grüner Unit-Tests brechen:
/// M2 schreibt Ogg/Opus, whisper.cpp liest in diesem Build nur WAV.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:echonote_audio_engine/echonote_audio_engine.dart';
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_model_manager/echonote_model_manager.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:flutter_test/flutter_test.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';
String get _whisperBin => '$_cache/whisper.cpp/build/bin/whisper-cli';
String get _whisperModel => '$_cache/models/ggml-large-v3-turbo.bin';
String get _sourceAudio => '$_cache/audio/slice_10min.wav';

bool get _assetsPresent =>
    File(_whisperBin).existsSync() &&
    File(_whisperModel).existsSync() &&
    File(_sourceAudio).existsSync();

void main() {
  test(
    'REAL-PFAD: echtes Audio → M2-Segment → Queue → ModelManager → whisper.cpp '
    '→ persistierte Sätze → Suche',
    () async {
      final tmp = Directory.systemTemp.createTempSync('echonote_m3_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final audioDir = '${tmp.path}/audio';
      Directory(audioDir).createSync(recursive: true);

      // ---------------------------------------------------------------
      // 1) Echtes Audio als PCM besorgen (so, wie es das Mikrofon liefert)
      // ---------------------------------------------------------------
      final pcmPath = '${tmp.path}/source.pcm';
      final conv = await Process.run('ffmpeg', [
        '-hide_banner', '-loglevel', 'error', '-y',
        '-ss', '60', '-t', '15', '-i', _sourceAudio,
        '-ar', '16000', '-ac', '1', '-f', 's16le', pcmPath,
      ]);
      expect(conv.exitCode, 0, reason: 'Testaudio konnte nicht erzeugt werden');
      final pcm = await File(pcmPath).readAsBytes();
      expect(pcm.length, PcmFormat.bytesForMs(15000));

      // ---------------------------------------------------------------
      // 2) Durch die ECHTE M2-Engine schreiben (Opus, fsync, finalisiert)
      // ---------------------------------------------------------------
      final writer = SegmentWriter(
        audioDir: audioDir,
        encoder: const FfmpegOpusEncoder(),
        segmentDuration: const Duration(seconds: 15),
      );
      await writer.open();
      final written = <SegmentInfo>[];
      writer.segments.listen(written.add);
      await writer.add(Uint8List.fromList(pcm));
      await writer.close();

      expect(written, hasLength(1), reason: 'genau ein finalisiertes Segment');
      final produced = written.single;
      expect(File(produced.opusPath).existsSync(), isTrue);
      expect(produced.opusPath, endsWith('.opus'));
      expect(produced.sha256.length, 64);

      // ---------------------------------------------------------------
      // 3) Persistenz wie im Betrieb (Projekt/Aufnahme/Segment)
      // ---------------------------------------------------------------
      final db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/db.sqlite')));
      addTearDown(db.close);
      final segments = DriftSegmentRepository(db);
      final transcripts = DriftTranscriptRepository(db);

      const projectId = ProjectId('p1');
      const recordingId = RecordingId('r1');
      const segmentId = SegmentId('seg-1');
      const segmentStartMs = 600000; // Segment liegt bei 10:00 der Aufnahme

      await DriftProjectRepository(db).create(Project(
        id: projectId,
        name: 'Vorlesung',
        createdAt: DateTime(2026),
        storagePath: tmp.path,
      ));
      await DriftRecordingRepository(db).upsert(Recording(
        id: recordingId,
        projectId: projectId,
        title: 'Mittelalterliche Philosophie',
        startedAt: DateTime(2026),
      ));
      await segments.upsert(Segment(
        id: segmentId,
        recordingId: recordingId,
        index: produced.index,
        filePath: produced.opusPath,
        startMs: segmentStartMs,
        endMs: segmentStartMs + produced.durationMs,
        byteSize: produced.byteSize,
        sha256: produced.sha256,
        finalized: true,
      ));

      // ---------------------------------------------------------------
      // 4) Queue unter der Modell-Sperre laufen lassen (echtes whisper.cpp)
      // ---------------------------------------------------------------
      final manager = SequentialModelManager();
      final queue = TranscriptionQueue(
        engine: WhisperTranscriptionEngine(
          runner: WhisperCliRunner(WhisperOptions(
            binaryPath: _whisperBin,
            modelPath: _whisperModel,
          )),
        ),
        segments: segments,
        transcripts: transcripts,
      );

      final run = await manager.withModel(
        ModelKind.whisper,
        () => queue.drain(),
      );

      expect(run.isOk, isTrue);
      final result = run.valueOrNull!;
      expect(result.transcribed, 1, reason: 'das Segment wurde transkribiert');
      expect(result.failed, 0);
      expect(result.deadLettered, 0);

      // Die Sperre ist nach getaner Arbeit wieder frei (LLM dürfte jetzt laden).
      expect(manager.active, isNull);

      // ---------------------------------------------------------------
      // 5) Ergebnis in der DB prüfen — Inhalt, Zeitachse, Rückverweis
      // ---------------------------------------------------------------
      final sentences = (await transcripts.bySegment(segmentId)).valueOrNull!;
      expect(sentences, isNotEmpty,
          reason: 'aus echtem Sprachaudio müssen Sätze entstehen');

      final joined = sentences.map((s) => s.text).join(' ').toLowerCase();
      expect(joined.trim(), isNotEmpty);
      // Fachbegriff aus genau dieser Passage der echten Vorlesung:
      expect(joined, contains('philosoph'),
          reason: 'Transkript muss den tatsächlich gesprochenen Inhalt tragen');

      for (final s in sentences) {
        // Zeiten liegen auf der Gesamtzeitachse …
        expect(s.startMs, greaterThanOrEqualTo(segmentStartMs));
        expect(s.endMs, lessThanOrEqualTo(segmentStartMs + 16000));
        // … der Rückverweis bleibt segment-relativ (Sprung in die Datei).
        expect(s.audioRef.segmentId, segmentId);
        expect(s.audioRef.offsetMs, lessThan(16000));
        expect(s.confidence, inInclusiveRange(0.0, 1.0));
        expect(s.model, contains('whisper'));
      }

      // Segmentstatus ist fortgeschrieben
      final segAfter =
          (await segments.byRecording(recordingId)).valueOrNull!.single;
      expect(segAfter.transcriptionStatus, TranscriptionStatus.transcribed);

      // ---------------------------------------------------------------
      // 6) Suche findet den transkribierten Inhalt (FTS über den Real-Pfad)
      // ---------------------------------------------------------------
      final hits = (await transcripts.search('Philosophen')).valueOrNull!;
      expect(hits, isNotEmpty, reason: 'FTS muss den echten Inhalt finden');
      expect(hits.first.audioRef.segmentId, segmentId);
    },
    skip: _assetsPresent
        ? null
        : 'whisper-cli/Modell/Testaudio fehlen (siehe ~/echonote-spike-cache)',
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
