/// Crash-sicheres, segmentiertes Schreiben der Aufnahme (M2, Kap. 02/13).
///
/// Schreibmodell (der eigentliche Datenschutz gegen Absturz):
///
/// ```
/// <audioDir>/
/// ├── part_0001.opus        fertig, finalisiert, unveränderlich
/// ├── part_0002.opus
/// └── .scratch/
///     └── seg_0003.pcm      OFFENES Segment als rohes PCM (fsync im Sekundentakt)
/// ```
///
/// Rohes PCM ist bewusst der Zwischenspeicher: Es hat **keinen Container-Zustand**,
/// d. h. ein abgeschnittenes Dateiende ist trotzdem gültiges Audio. Ein hart
/// abgebrochenes Ogg/Opus wäre dagegen beschädigt. Verlust bei Absturz ≤ das noch
/// nicht `fsync`te Tail (Standard: ≤ 1 s).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'opus_encoder.dart';
import 'pcm_source.dart';

/// Ergebnis eines fertig geschriebenen Segments.
final class SegmentInfo {
  const SegmentInfo({
    required this.index,
    required this.opusPath,
    required this.startMs,
    required this.endMs,
    required this.byteSize,
    required this.sha256,
    required this.recovered,
  });

  final int index;
  final String opusPath;
  final int startMs;
  final int endMs;
  final int byteSize;
  final String sha256;

  /// true = nach einem Absturz aus dem Scratch rekonstruiert.
  final bool recovered;

  int get durationMs => endMs - startMs;
}

String scratchDirOf(String audioDir) => '$audioDir/.scratch';
String _scratchPath(String audioDir, int index) =>
    '${scratchDirOf(audioDir)}/seg_${index.toString().padLeft(4, '0')}.pcm';
String _opusPath(String audioDir, int index) =>
    '$audioDir/part_${index.toString().padLeft(4, '0')}.opus';

/// Nimmt PCM-Blöcke entgegen, rollt segmentweise und finalisiert nach Opus.
final class SegmentWriter {
  SegmentWriter({
    required this.audioDir,
    required this.encoder,
    this.segmentDuration = const Duration(minutes: 5),
    this.fsyncInterval = const Duration(seconds: 1),
    int startIndex = 1,
  }) : _index = startIndex;

  final String audioDir;
  final OpusEncoder encoder;
  final Duration segmentDuration;
  final Duration fsyncInterval;

  final _segments = StreamController<SegmentInfo>.broadcast();
  Stream<SegmentInfo> get segments => _segments.stream;

  int _index;
  RandomAccessFile? _scratch;
  int _bytesInSegment = 0;
  int _bytesSinceSync = 0;

  int get currentIndex => _index;

  late final int _segmentBytes = PcmFormat.bytesForMs(segmentDuration.inMilliseconds);
  late final int _syncBytes = PcmFormat.bytesForMs(fsyncInterval.inMilliseconds);

  Future<void> open() async {
    await Directory(scratchDirOf(audioDir)).create(recursive: true);
    await _openScratch();
  }

  Future<void> _openScratch() async {
    _scratch = await File(_scratchPath(audioDir, _index))
        .open(mode: FileMode.writeOnly);
    _bytesInSegment = 0;
    _bytesSinceSync = 0;
  }

  // Alle schreibenden Operationen laufen streng nacheinander. Ohne das kann ein
  // neuer Chunk mitten in `finalizeCurrent()` eintreffen (Stream.listen wartet
  // async-Callbacks NICHT ab) und trifft auf ein geschlossenes Scratch.
  Future<void> _lock = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final done = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        done.complete(await action());
      } catch (e, st) {
        done.completeError(e, st);
      }
    });
    return done.future;
  }

  /// Nimmt PCM auf; rollt automatisch bei Erreichen der Segmentlänge.
  Future<void> add(Uint8List chunk) => _serialized(() => _addUnlocked(chunk));

  Future<void> _addUnlocked(Uint8List chunk) async {
    var offset = 0;
    while (offset < chunk.length) {
      final room = _segmentBytes - _bytesInSegment;
      final take = (chunk.length - offset) < room ? (chunk.length - offset) : room;
      final slice = Uint8List.sublistView(chunk, offset, offset + take);

      await _scratch!.writeFrom(slice);
      _bytesInSegment += take;
      _bytesSinceSync += take;
      offset += take;

      // Regelmäßig auf Platte festschreiben → begrenzt den Crash-Verlust.
      if (_bytesSinceSync >= _syncBytes) {
        await _scratch!.flush();
        _bytesSinceSync = 0;
      }
      if (_bytesInSegment >= _segmentBytes) {
        await _finalizeUnlocked(); // bereits im Lock — nicht erneut sperren
      }
    }
  }

  /// Schließt das offene Segment ab: fsync → Opus → Hash → nächstes Segment.
  /// Leere Segmente werden verworfen (kein 0-Byte-Artefakt).
  Future<SegmentInfo?> finalizeCurrent() => _serialized(_finalizeUnlocked);

  Future<SegmentInfo?> _finalizeUnlocked() async {
    final f = _scratch;
    if (f == null) return null;
    await f.flush();
    await f.close();
    _scratch = null;

    final pcmPath = _scratchPath(audioDir, _index);
    final bytes = _bytesInSegment;
    if (bytes == 0) {
      await File(pcmPath).delete().catchError((_) => File(pcmPath));
      await _openScratch();
      return null;
    }

    final info = await _encodeScratch(
      audioDir: audioDir,
      encoder: encoder,
      index: _index,
      pcmBytes: bytes,
      startMs: timelineMs,
      recovered: false,
    );
    _segments.add(info);

    timelineMs += PcmFormat.msForBytes(bytes);
    _index++;
    await _openScratch();
    return info;
  }

  /// Beendet das Schreiben (finalisiert ein ggf. offenes Segment).
  Future<SegmentInfo?> close() => _serialized(_closeUnlocked);

  Future<SegmentInfo?> _closeUnlocked() async {
    final last = await _finalizeUnlocked();
    final f = _scratch;
    _scratch = null;
    if (f != null) {
      await f.close();
      // Das frisch geöffnete, leere Scratch wieder entfernen.
      await File(_scratchPath(audioDir, _index))
          .delete()
          .catchError((_) => File(_scratchPath(audioDir, _index)));
    }
    await _segments.close();
    return last;
  }

  /// Startzeit des aktuellen Segments auf der Gesamtzeitachse (Recovery setzt fort).
  int timelineMs = 0;
}

/// Gemeinsame Encode-Logik für regulären Abschluss und Recovery.
Future<SegmentInfo> _encodeScratch({
  required String audioDir,
  required OpusEncoder encoder,
  required int index,
  required int pcmBytes,
  required int startMs,
  required bool recovered,
}) async {
  final pcmPath = _scratchPath(audioDir, index);
  final opusPath = _opusPath(audioDir, index);

  await encoder.encode(pcmPath: pcmPath, opusPath: opusPath);

  final opusFile = File(opusPath);
  final digest = sha256.convert(await opusFile.readAsBytes()).toString();
  final size = await opusFile.length();

  // Erst nach erfolgreichem Encoding + Hash das Scratch entfernen.
  await File(pcmPath).delete().catchError((_) => File(pcmPath));

  return SegmentInfo(
    index: index,
    opusPath: opusPath,
    startMs: startMs,
    endMs: startMs + PcmFormat.msForBytes(pcmBytes),
    byteSize: size,
    sha256: digest,
    recovered: recovered,
  );
}

/// Stellt nach einem Absturz liegengebliebene Scratch-Segmente wieder her.
///
/// Wird beim Start aufgerufen (Kap. 13). Jedes gefundene `.pcm` wird zu einem
/// regulären Opus-Segment finalisiert — der Verlust beschränkt sich auf das
/// zuletzt nicht mehr `fsync`te Tail.
final class RecoveryService {
  const RecoveryService({required this.audioDir, required this.encoder});

  final String audioDir;
  final OpusEncoder encoder;

  Future<List<SegmentInfo>> recover({int timelineStartMs = 0}) async {
    final dir = Directory(scratchDirOf(audioDir));
    if (!dir.existsSync()) return const [];

    final leftovers = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.pcm'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

    final result = <SegmentInfo>[];
    var timeline = timelineStartMs;

    for (final f in leftovers) {
      final size = await f.length();
      final index = indexFromScratchPath(f.path);
      if (size == 0) {
        await f.delete().catchError((_) => f);
        continue;
      }
      final info = await _encodeScratch(
        audioDir: audioDir,
        encoder: encoder,
        index: index,
        pcmBytes: size,
        startMs: timeline,
        recovered: true,
      );
      timeline = info.endMs;
      result.add(info);
    }
    return result;
  }
}

/// Liest die Segmentnummer aus dem Namen einer Scratch-Datei (`seg_0003.pcm`).
///
/// Öffentlich, damit Tests die **echte** Logik prüfen und nicht eine Kopie
/// davon — dieselbe Überlegung wie bei `purgeOrphans` in `database`.
///
/// Zwei Dinge, die die frühere Fassung (`path.split('/').last`, dann alle
/// Nicht-Ziffern entfernen) falsch machte:
///
/// 1. Sie zerlegte einen **vom Betriebssystem gelieferten** Pfad an `/`. Unter
///    Windows kommt er mit `\` — `split('/')` liefert dann den ganzen Pfad.
/// 2. Sie sammelte die Ziffern aus dem gesamten Namen ein. Kombiniert mit (1)
///    ergäbe `…\rec-1753…\seg_0003.pcm` die Nummer 17530003, also
///    `part_17530003.opus`: kein Fehler, keine Ausnahme, nur ein falsches
///    Segment — und das ausgerechnet in der Wiederherstellung nach einem
///    Absturz, dem am seltensten geübten Pfad.
///
/// Jetzt trägt das **verankerte Muster** die Arbeit: Es greift die Nummer
/// direkt vor `.pcm` ab, unabhängig davon, was davor steht. `p.basename` bleibt
/// davor, weil es die Absicht ausdrückt und Pfade nicht als Strings zerlegt.
int indexFromScratchPath(String path) {
  final match = RegExp(r'seg_(\d+)\.pcm$').firstMatch(p.basename(path));
  return match == null ? 0 : int.parse(match.group(1)!);
}
