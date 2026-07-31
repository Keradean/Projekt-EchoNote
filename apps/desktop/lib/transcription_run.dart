/// Laufzustand der Transkription — **auf App-Ebene, nicht in der Seite**.
///
/// Warum das ein eigener Zustand ist und nicht ein `bool` im Seiten-State:
/// Ein Lauf dauert auf dem FLOOR Minuten bis über eine Viertelstunde. Hing er
/// am Leben der Seite, war jeder Seitenwechsel währenddessen eine Bruchstelle —
/// beim ersten echten Gebrauch riss genau dort der Faden: Die Fortsetzung nach
/// `await` lief gegen ein entsorgtes Widget, das fertige Transkript wurde nie
/// angezeigt, und die Fertig-Meldung erschien nie
/// (siehe `docs/BEFUND-transkript-anzeige.md`).
///
/// Hier liegt der Zustand im Provider-Container: Er überlebt jeden
/// Seitenwechsel, das Auffrischen macht der Controller selbst — und zwar für
/// **alle** Aufnahmen, die der Lauf angefasst hat, nicht nur für die gerade
/// geöffnete.
library;

import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'di.dart';

sealed class TranscriptionRunState {
  const TranscriptionRunState();
}

/// Kein Lauf, kein Ergebnis zu melden.
final class TranscriptionIdle extends TranscriptionRunState {
  const TranscriptionIdle();
}

final class TranscriptionRunning extends TranscriptionRunState {
  const TranscriptionRunning({required this.startedAt, required this.queued});

  final DateTime startedAt;

  /// Zahl der offenen Segmente beim Start — die einzige Größe, die vor dem Lauf
  /// bekannt ist. Ein Fortschrittsbalken wäre gelogen: Whisper meldet zwischen
  /// den Segmenten nichts.
  final int queued;
}

/// Ergebnis des letzten Laufs. Bleibt stehen, bis es zur Kenntnis genommen wird
/// — die verschwindende Snackbar war der Grund, warum niemand mitbekam, dass
/// der Lauf überhaupt fertig wurde.
final class TranscriptionFinished extends TranscriptionRunState {
  const TranscriptionFinished({
    required this.startedAt,
    required this.finishedAt,
    this.result,
    this.error,
  });

  final DateTime startedAt;
  final DateTime finishedAt;

  /// Genau eines von beiden ist gesetzt.
  final QueueRunResult? result;
  final AppError? error;

  Duration get duration => finishedAt.difference(startedAt);
  bool get isError => error != null;
}

final class TranscriptionRunController extends Notifier<TranscriptionRunState> {
  @override
  TranscriptionRunState build() => const TranscriptionIdle();

  bool get isRunning => state is TranscriptionRunning;

  /// Startet einen Lauf über **alle** offenen Segmente.
  ///
  /// Ein zweiter Start während eines Laufs wird abgewiesen: Die Modell-Sperre
  /// würde ihn ohnehin serialisieren, aber der Nutzer bekäme zwei Anzeigen für
  /// einen Vorgang.
  Future<void> start() async {
    if (isRunning) return;

    final startedAt = DateTime.now();
    final queued = (await ref.read(segmentRepositoryProvider).pending())
        .fold((list) => list.length, (_) => 0);
    state = TranscriptionRunning(startedAt: startedAt, queued: queued);

    final outcome = await ref.read(runTranscriptionProvider)();

    // Erst auffrischen, dann fertig melden — sonst könnte eine Seite auf die
    // Fertig-Meldung reagieren und dabei noch das alte Transkript lesen.
    if (outcome case Ok(:final value)) {
      for (final id in value.affectedRecordings) {
        ref.invalidate(transcriptProvider(id));
      }
    }

    state = TranscriptionFinished(
      startedAt: startedAt,
      finishedAt: DateTime.now(),
      result: outcome.valueOrNull,
      error: outcome.fold((_) => null, (e) => e),
    );
  }

  /// Nimmt das Ergebnis zur Kenntnis und räumt die Anzeige.
  void acknowledge() {
    if (state is TranscriptionFinished) state = const TranscriptionIdle();
  }
}

final transcriptionRunProvider =
    NotifierProvider<TranscriptionRunController, TranscriptionRunState>(
        TranscriptionRunController.new);
