/// Abbildung Transkript → Audioposition (M4).
///
/// Die Aufnahme liegt in **mehreren Dateien** (`part_0001.opus`, …). Ein Satz
/// trägt zwei verschiedene Zeiten, die man nicht verwechseln darf:
///
/// - `startMs` — Position auf der **Gesamtzeitachse** der Aufnahme (Anzeige)
/// - `audioRef.offsetMs` — Position **innerhalb der Segmentdatei** (Wiedergabe)
///
/// Genau hier landet ein Rechenfehler still auf der falschen Stelle: Wer die
/// Gesamtzeit direkt an den Player gibt, springt bei Segment 3 um zehn Minuten
/// daneben. Diese Klasse kapselt die Umrechnung und ist bewusst rein/testbar.
library;

import '../echonote_domain.dart';

/// Konkreter Ort in einer Audiodatei.
final class AudioLocation {
  const AudioLocation({
    required this.segmentId,
    required this.filePath,
    required this.offsetMs,
  });

  final SegmentId segmentId;
  final String filePath;

  /// Offset **innerhalb** von [filePath] — das, was der Player braucht.
  final int offsetMs;

  @override
  String toString() => 'AudioLocation($filePath +${offsetMs}ms)';
}

/// Löst Sätze und absolute Zeitpunkte in Datei + Offset auf.
final class AudioLocator {
  AudioLocator(List<Segment> segments)
      : _segments = List.of(segments)
          ..sort((a, b) => a.startMs.compareTo(b.startMs));

  final List<Segment> _segments;

  List<Segment> get segments => List.unmodifiable(_segments);

  /// Gesamtdauer der Aufnahme über alle Segmente.
  int get totalDurationMs =>
      _segments.isEmpty ? 0 : _segments.last.endMs - _segments.first.startMs;

  /// Ort eines Satzes.
  ///
  /// Nutzt bewusst `audioRef` — die von der Transkription **gemessene**
  /// segment-relative Position — statt `startMs - segment.startMs` nachzurechnen.
  /// Beide müssen übereinstimmen; [verifyConsistency] prüft das.
  AudioLocation? locateSentence(TranscriptSentence sentence) {
    final segment = _byId(sentence.audioRef.segmentId);
    if (segment == null) return null;
    return AudioLocation(
      segmentId: segment.id,
      filePath: segment.filePath,
      offsetMs: sentence.audioRef.offsetMs.clamp(
        0,
        (segment.endMs - segment.startMs).clamp(0, 1 << 62),
      ),
    );
  }

  /// Ort eines absoluten Zeitpunkts auf der Gesamtzeitachse (Seekbar).
  AudioLocation? locateAbsolute(int absoluteMs) {
    for (final s in _segments) {
      // Halboffenes Intervall [start, end): der Zeitpunkt exakt am Segmentende
      // gehört bereits zum nächsten Segment — sonst gäbe es zwei gültige Orte.
      if (absoluteMs >= s.startMs && absoluteMs < s.endMs) {
        return AudioLocation(
          segmentId: s.id,
          filePath: s.filePath,
          offsetMs: absoluteMs - s.startMs,
        );
      }
    }
    // Exakt am Ende der Aufnahme: auf das letzte Segment abbilden.
    if (_segments.isNotEmpty && absoluteMs == _segments.last.endMs) {
      final last = _segments.last;
      return AudioLocation(
        segmentId: last.id,
        filePath: last.filePath,
        offsetMs: last.endMs - last.startMs,
      );
    }
    return null;
  }

  /// Rechnet einen Ort zurück auf die Gesamtzeitachse (für die Fortschrittsanzeige).
  int? toAbsolute(AudioLocation location) {
    final segment = _byId(location.segmentId);
    if (segment == null) return null;
    return segment.startMs + location.offsetMs;
  }

  /// Prüft, ob `audioRef` und die Gesamtzeit eines Satzes zueinander passen.
  ///
  /// Erwartung: `audioRef.offsetMs == startMs - segment.startMs`. Weicht das ab,
  /// stimmt eine der beiden Zeitachsen nicht — der Klick landet dann still an der
  /// falschen Stelle. Liefert die Abweichung in ms (0 = konsistent).
  int? consistencyDeltaMs(TranscriptSentence sentence) {
    final segment = _byId(sentence.audioRef.segmentId);
    if (segment == null) return null;
    final derived = sentence.startMs - segment.startMs;
    return sentence.audioRef.offsetMs - derived;
  }

  Segment? _byId(SegmentId id) {
    for (final s in _segments) {
      if (s.id == id) return s;
    }
    return null;
  }
}
