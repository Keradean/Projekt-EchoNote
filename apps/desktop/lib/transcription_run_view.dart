/// Anzeige des Transkriptionslaufs (Punkt 2).
///
/// Gehört in die AppBar **jeder** Seite, von der aus man den Lauf verlassen
/// kann. Der Zustand liegt in `transcriptionRunProvider` und überlebt den
/// Seitenwechsel; dieses Widget zeigt ihn nur an.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'transcription_run.dart';

class TranscriptionRunIndicator extends ConsumerStatefulWidget {
  const TranscriptionRunIndicator({super.key});

  @override
  ConsumerState<TranscriptionRunIndicator> createState() =>
      _TranscriptionRunIndicatorState();
}

class _TranscriptionRunIndicatorState
    extends ConsumerState<TranscriptionRunIndicator> {
  Timer? _tick;

  /// Die verstrichene Zeit ist die einzige ehrliche Fortschrittsangabe, die es
  /// hier gibt: whisper.cpp meldet innerhalb eines Segments nichts. Ein
  /// Balken, der so tut, als kenne er den Rest, wäre erfunden.
  void _ensureTicking(bool ticking) {
    if (ticking && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!ticking && _tick != null) {
      _tick!.cancel();
      _tick = null;
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(transcriptionRunProvider);
    _ensureTicking(
        state is TranscriptionRunning || state is TranscriptionScheduled);

    return switch (state) {
      TranscriptionIdle() => const SizedBox.shrink(),
      TranscriptionScheduled(:final startsAt) => _Countdown(startsAt: startsAt),
      TranscriptionRunning(:final startedAt, :final queued) => Tooltip(
          message: 'Transkription läuft seit ${_hms(DateTime.now().difference(startedAt))} '
              '— $queued ${queued == 1 ? 'Segment' : 'Segmente'} in der '
              'Warteschlange.\nDas Fenster darf gewechselt werden, der Lauf '
              'läuft weiter.',
          child: Padding(
            key: const Key('transcription-running'),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(_hms(DateTime.now().difference(startedAt))),
              ],
            ),
          ),
        ),
      TranscriptionFinished() => _FinishedChip(state: state),
    };
  }
}

/// Die Frist zwischen Aufnahme-Ende und automatischem Start.
///
/// Sie steht in der Leiste und nicht auf der Aufnahmeseite, damit sie den
/// Seitenwechsel übersteht: Wer nach dem Stoppen sofort weiterblättert, muss
/// „Später" trotzdem noch erreichen können.
class _Countdown extends ConsumerWidget {
  const _Countdown({required this.startsAt});
  final DateTime startsAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final left = startsAt.difference(DateTime.now());
    final seconds = left.isNegative ? 0 : left.inSeconds + 1;

    return Padding(
      key: const Key('transcription-scheduled'),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, size: 18),
          const SizedBox(width: 6),
          Text('Transkription startet in $seconds s'),
          const SizedBox(width: 8),
          TextButton(
            key: const Key('postpone-transcription'),
            onPressed: () =>
                ref.read(transcriptionRunProvider.notifier).postpone(),
            child: const Text('Später'),
          ),
        ],
      ),
    );
  }
}

/// Bleibt stehen, bis sie angetippt wird.
///
/// Absicht: Die Fertig-Meldung war bisher eine Snackbar, die nach Sekunden
/// verschwand — wer in der Zwischenzeit woanders war, erfuhr nie, dass der
/// Lauf durch war.
class _FinishedChip extends ConsumerWidget {
  const _FinishedChip({required this.state});
  final TranscriptionFinished state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final error = state.error;
    final result = state.result;

    final (icon, color, label) = error != null
        ? (Icons.error_outline, scheme.error, 'Fehlgeschlagen')
        : result!.failed + result.deadLettered > 0
            ? (
                Icons.warning_amber_outlined,
                scheme.error,
                '${result.transcribed} von '
                    '${result.processed.length} Segmenten'
              )
            : (
                Icons.check_circle_outline,
                scheme.primary,
                '${result.transcribed} '
                    '${result.transcribed == 1 ? 'Segment' : 'Segmente'}'
              );

    return Tooltip(
      message: error != null
          ? 'Transkription fehlgeschlagen: ${error.userMessage}\n'
              'Dauer: ${_hms(state.duration)}. Zum Ausblenden antippen.'
          : 'Transkription fertig in ${_hms(state.duration)}: '
              '${result!.transcribed} transkribiert, ${result.failed} Fehler, '
              '${result.deadLettered} aufgegeben.\nZum Ausblenden antippen.',
      child: InkWell(
        key: const Key('transcription-finished'),
        onTap: () => ref.read(transcriptionRunProvider.notifier).acknowledge(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

String _hms(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
}
