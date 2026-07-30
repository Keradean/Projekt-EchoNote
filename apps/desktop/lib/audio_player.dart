/// Audiowiedergabe für den Sprung zur Originalstelle (M4).
///
/// Spielt die **Segmentdateien** ab. Die Umrechnung Satz → Datei + Offset macht
/// [AudioLocator] aus dem Domain-Package; hier wird nur abgespielt und gesucht.
library;

import 'dart:async';

import 'package:echonote_domain/echonote_domain.dart';
import 'package:media_kit/media_kit.dart';

/// Aktueller Wiedergabezustand, umgerechnet auf die **Gesamtzeitachse**.
final class PlaybackState {
  const PlaybackState({
    required this.playing,
    required this.absoluteMs,
    this.segmentId,
  });

  final bool playing;
  final int absoluteMs;
  final SegmentId? segmentId;

  static const idle = PlaybackState(playing: false, absoluteMs: 0);
}

/// Dünne Hülle um media_kit (libmpv), die in Segmentdateien positioniert.
final class SegmentAudioPlayer {
  SegmentAudioPlayer({AudioLocator? locator})
      // ignore: prefer_initializing_formals
      : _locator = locator;

  /// libmpv wird **erst beim ersten Sprung** gestartet.
  ///
  /// Wer nur liest, sucht oder zusammenfasst, braucht keine Audio-Ausgabe —
  /// und ohne diese Verzögerung müsste jeder Widget-Test der Seite die
  /// native Wiedergabe hochfahren, obwohl er sie gar nicht prüft.
  Player? _playerOrNull;
  List<StreamSubscription<dynamic>> _subs = const [];

  Player get _player {
    final existing = _playerOrNull;
    if (existing != null) return existing;
    final created = Player();
    _playerOrNull = created;
    _subs = [
      created.stream.playing.listen((p) => _emit(playing: p)),
      created.stream.position.listen((pos) => _emit(positionInFile: pos)),
    ];
    return created;
  }

  AudioLocator? _locator;

  SegmentId? _openSegment;
  bool _playing = false;
  int _absoluteMs = 0;

  /// Zielposition eines laufenden Sprungs (Gesamtzeitachse).
  ///
  /// Nötig, weil libmpv nach `open()` zunächst Position 0 meldet: Ohne diese
  /// Klammer würde die gemeldete 0 das Sprungziel überschreiben und die Anzeige
  /// zeigte den **Segmentanfang** statt der angesprungenen Stelle — bei Segment 3
  /// wären das zehn Minuten daneben.
  int? _pendingTargetMs;

  final _state = StreamController<PlaybackState>.broadcast();
  Stream<PlaybackState> get state => _state.stream;
  PlaybackState get current => PlaybackState(
        playing: _playing,
        absoluteMs: _absoluteMs,
        segmentId: _openSegment,
      );

  set locator(AudioLocator value) => _locator = value;

  void _emit({bool? playing, Duration? positionInFile}) {
    if (playing != null) _playing = playing;

    if (positionInFile != null && _openSegment != null) {
      final loc = AudioLocation(
        segmentId: _openSegment!,
        filePath: '',
        offsetMs: positionInFile.inMilliseconds,
      );
      final reported =
          _locator?.toAbsolute(loc) ?? positionInFile.inMilliseconds;
      final target = _pendingTargetMs;

      if (target == null) {
        _absoluteMs = reported;
      } else if ((reported - target).abs() <= _seekToleranceMs) {
        // Der Seek ist angekommen — ab jetzt führt wieder der Player.
        _pendingTargetMs = null;
        _absoluteMs = reported;
      }
      // Sonst: Meldung stammt noch von vor dem Seek und wird verworfen.
    }
    if (!_state.isClosed) _state.add(current);
  }

  /// Toleranz, ab der eine gemeldete Position als „Seek angekommen" gilt.
  static const _seekToleranceMs = 1500;

  /// Springt zur Originalstelle eines Satzes und spielt ab.
  Future<void> jumpToSentence(TranscriptSentence sentence) async {
    final loc = _locator?.locateSentence(sentence);
    if (loc == null) return;
    await _openAndSeek(loc);
  }

  /// Springt auf eine absolute Position der Gesamtaufnahme.
  Future<void> jumpToAbsolute(int absoluteMs) async {
    final loc = _locator?.locateAbsolute(absoluteMs);
    if (loc == null) return;
    await _openAndSeek(loc);
  }

  Future<void> _openAndSeek(AudioLocation loc) async {
    // Zielposition VOR dem Öffnen festhalten: libmpv meldet direkt nach `open()`
    // Position 0, und diese Meldung darf das Ziel nicht überschreiben.
    final target = _locator?.toAbsolute(loc) ?? loc.offsetMs;
    _pendingTargetMs = target;
    _absoluteMs = target;

    // Datei nur wechseln, wenn nötig — sonst reicht ein Seek.
    if (_openSegment != loc.segmentId) {
      await _player.open(Media(loc.filePath), play: false);
      _openSegment = loc.segmentId;
    }
    await _player.seek(Duration(milliseconds: loc.offsetMs));
    await _player.play();

    _playing = true;
    _absoluteMs = target;
    if (!_state.isClosed) _state.add(current);
  }

  Future<void> togglePlayPause() =>
      _playing ? _player.pause() : _player.play();

  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _state.close();
    // Nie gesprungen = nie gestartet: dann gibt es auch nichts freizugeben.
    await _playerOrNull?.dispose();
  }
}
