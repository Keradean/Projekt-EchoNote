/// Aufnehmen (M8) — der Startknopf für die Engine aus M2.
///
/// Die Engine ist seit M2 fertig und kill-getestet; hier kommt nur die
/// Bedienung dazu. Zwei Dinge muss die Oberfläche trotzdem ernst nehmen:
///
/// 1. **Sichtbarer Aufnahmeindikator** (Kap. 08, Minimalprinzip): Ein Programm,
///    das das Mikrofon benutzt, muss das unübersehbar zeigen.
/// 2. **Fertige Segmente sichtbar zählen.** Das ist die nutzerseitige Zusage des
///    crash-sicheren Schreibmodells: Was hier steht, liegt bereits unveränderlich
///    auf der Platte und überlebt einen Absturz. Ein bloßer Zähler „Sekunden"
///    verspräche das nicht.
library;

import 'dart:async';

import 'package:echonote_audio_engine/echonote_audio_engine.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'di.dart';
import 'transcript_page.dart';
import 'transcription_run.dart';
import 'transcription_run_view.dart';

class RecordingPage extends ConsumerStatefulWidget {
  const RecordingPage({super.key, required this.project});
  final Project project;

  @override
  ConsumerState<RecordingPage> createState() => _RecordingPageState();
}

class _RecordingPageState extends ConsumerState<RecordingPage> {
  Recording? _recording;
  AudioRecordingController? _controller;
  StreamSubscription<SegmentInfo>? _segmentSub;
  StreamSubscription<RecordingStatus>? _statusSub;
  Timer? _ticker;

  RecordingStatus _state = RecordingStatus.idle;
  int _elapsedMs = 0;
  int _persistedMs = 0;
  final List<SegmentInfo> _segments = [];
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _ticker?.cancel();
    _segmentSub?.cancel();
    _statusSub?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final created = await ref.read(startRecordingProvider)(widget.project.id);
    if (!mounted) return;
    final recording = created.valueOrNull;
    if (recording == null) {
      setState(() {
        _busy = false;
        _error = created.fold((_) => null, (e) => e.userMessage);
      });
      return;
    }

    final controller = ref.read(recordingControllerProvider(recording.id));
    _segmentSub = controller.segments.listen((s) {
      if (!mounted) return;
      setState(() {
        _segments.add(s);
        _persistedMs = s.endMs;
      });
    });
    _statusSub = controller.status().listen((s) {
      if (mounted) setState(() => _state = s);
    });

    final started = await controller.start(widget.project.id);
    if (!mounted) return;
    if (started.isErr) {
      setState(() {
        _busy = false;
        _error = started.fold((_) => null, (e) => e.userMessage);
      });
      return;
    }

    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_state == RecordingStatus.recording) {
        setState(() => _elapsedMs += 1000);
      }
    });

    setState(() {
      _recording = recording;
      _controller = controller;
      _busy = false;
    });
  }

  Future<void> _pauseOrResume() async {
    final c = _controller;
    if (c == null) return;
    setState(() => _busy = true);
    if (_state == RecordingStatus.recording) {
      await c.pause();
    } else {
      await c.resume();
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _stop() async {
    final c = _controller;
    final r = _recording;
    if (c == null || r == null) return;
    setState(() => _busy = true);

    await c.stop();
    _ticker?.cancel();
    // Maßgeblich ist die Zeitachse der geschriebenen Segmente, nicht die
    // Stoppuhr der Oberfläche: Was nicht auf der Platte liegt, gehört nicht
    // zur Aufnahme.
    await ref.read(finishRecordingProvider)(r, _persistedMs);
    ref.invalidate(recordingsProvider(widget.project.id));

    // Der Normalfall ist, dass man das Gesagte lesen will — also nicht erst
    // fragen. Aufschieben bleibt möglich (siehe `autoStartDelay`), weil die
    // Transkription das Whisper-Modell belegt und man mehrere Aufnahmen
    // hintereinander machen können muss.
    //
    // Kein Segment, kein Lauf: Ein Whisper-Start ohne Material wäre nur
    // Wartezeit.
    if (_segments.isNotEmpty) {
      ref.read(transcriptionRunProvider.notifier).scheduleAfterRecording(r.id);
    }

    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final running = _state == RecordingStatus.recording;
    final paused = _state == RecordingStatus.paused;
    final done = _state == RecordingStatus.done;

    return Scaffold(
      appBar: AppBar(
        title: Text('Aufnahme — ${widget.project.name}'),
        actions: const [TranscriptionRunIndicator()],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // --- Aufnahmeindikator: unübersehbar, solange das Mikrofon läuft
              if (running || paused)
                Container(
                  key: const Key('recording-indicator'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: running ? scheme.errorContainer : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        running ? Icons.fiber_manual_record : Icons.pause,
                        color: running ? scheme.error : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        running ? 'Mikrofon läuft' : 'Pausiert',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: running
                              ? scheme.onErrorContainer
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),

              Text(
                _formatDuration(_elapsedMs),
                key: const Key('elapsed'),
                style: theme.textTheme.displayMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                // Der ehrliche Satz zum Schreibmodell: gesichert ist, was als
                // Segment abgeschlossen wurde.
                '${_segments.length} '
                '${_segments.length == 1 ? 'Segment' : 'Segmente'} gesichert '
                '(${_formatDuration(_persistedMs)})',
                key: const Key('segment-count'),
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              if (running || paused) ...[
                const SizedBox(height: 4),
                Text(
                  'Abgeschlossene Segmente liegen unveränderlich auf der Platte '
                  'und überstehen einen Absturz. Das laufende Segment wird '
                  'jede Sekunde gesichert.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],

              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(
                  _error!,
                  key: const Key('recording-error'),
                  style: TextStyle(color: scheme.error),
                ),
              ],

              const SizedBox(height: 32),
              if (done)
                _DoneActions(
                  recording: _recording!,
                  segments: _segments.length,
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!running && !paused)
                      FilledButton.icon(
                        key: const Key('start-recording'),
                        onPressed: _busy ? null : _start,
                        icon: const Icon(Icons.mic),
                        label: const Text('Aufnahme starten'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 32, vertical: 20),
                        ),
                      ),
                    if (running || paused) ...[
                      OutlinedButton.icon(
                        key: const Key('pause-recording'),
                        onPressed: _busy ? null : _pauseOrResume,
                        icon: Icon(running ? Icons.pause : Icons.play_arrow),
                        label: Text(running ? 'Pause' : 'Weiter'),
                      ),
                      const SizedBox(width: 16),
                      FilledButton.icon(
                        key: const Key('stop-recording'),
                        onPressed: _busy ? null : _stop,
                        icon: const Icon(Icons.stop),
                        label: const Text('Aufnahme beenden'),
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nach dem Stopp: was von selbst passiert — und wie man es aufhält.
///
/// Die Transkription startet automatisch (Normalfall: Man will lesen, was man
/// aufgenommen hat). Sie belegt aber das Whisper-Modell und dauert auf dem
/// FLOOR; wer gleich weiteraufnehmen will, schiebt sie mit „Später" auf. Der
/// Zustand kommt aus dem Run-Controller, nicht aus dieser Seite — sonst wäre
/// die Frist mit dem ersten Seitenwechsel weg.
class _DoneActions extends ConsumerWidget {
  const _DoneActions({required this.recording, required this.segments});
  final Recording recording;
  final int segments;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(transcriptionRunProvider);

    return Column(
      children: [
        Text(
          segments == 0
              ? 'Aufnahme beendet — es wurde kein vollständiges Segment '
                  'geschrieben.'
              : 'Aufnahme beendet und gesichert.',
          key: const Key('recording-done'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        switch (run) {
          TranscriptionScheduled(:final startsAt) => _ScheduledNotice(
              startsAt: startsAt,
              onPostpone: () =>
                  ref.read(transcriptionRunProvider.notifier).postpone(),
            ),
          // Läuft schon einer — die neue Aufnahme reiht sich dort ein, ohne
          // dass ein zweiter Lauf beginnt.
          TranscriptionRunning() => const Text(
              'Wird transkribiert, sobald die laufende Transkription durch ist.',
              key: Key('queued-behind-run'),
              textAlign: TextAlign.center,
            ),
          _ => const SizedBox.shrink(),
        },
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('open-transcript'),
          onPressed: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => TranscriptPage(recordingId: recording.id),
            ),
          ),
          icon: const Icon(Icons.notes),
          label: const Text('Zum Transkript'),
        ),
      ],
    );
  }
}

class _ScheduledNotice extends StatefulWidget {
  const _ScheduledNotice({required this.startsAt, required this.onPostpone});
  final DateTime startsAt;
  final VoidCallback onPostpone;

  @override
  State<_ScheduledNotice> createState() => _ScheduledNoticeState();
}

class _ScheduledNoticeState extends State<_ScheduledNotice> {
  late final Timer _tick = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _tick; // startet den Zähler
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.startsAt.difference(DateTime.now());
    final seconds = left.isNegative ? 0 : left.inSeconds + 1;

    return Column(
      key: const Key('auto-transcription-notice'),
      children: [
        Text('Die Transkription startet in $seconds Sekunden.'),
        TextButton(
          key: const Key('postpone-transcription-inline'),
          onPressed: widget.onPostpone,
          // Ehrlich: „Später" verschiebt den Start, nicht die Arbeit — der
          // nächste Lauf nimmt diese Aufnahme mit.
          child: const Text('Später — erst noch weiter aufnehmen'),
        ),
      ],
    );
  }
}

String _formatDuration(int ms) {
  final d = Duration(milliseconds: ms);
  String p(int v) => v.toString().padLeft(2, '0');
  return '${p(d.inHours)}:${p(d.inMinutes % 60)}:${p(d.inSeconds % 60)}';
}
