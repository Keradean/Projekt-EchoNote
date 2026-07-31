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

import 'dart:async';

import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'di.dart';

/// Wartezeit zwischen Aufnahme-Ende und automatischem Start.
///
/// Ohne dieses Fenster gäbe es kein Aufschieben: Läuft whisper.cpp erst, ist
/// der Lauf nicht mehr sauber abzubrechen — ein Kill mitten im Segment wäre
/// die einzige Möglichkeit. Zehn Sekunden sind lang genug, um „Später" zu
/// treffen, und kurz genug, dass „automatisch" nicht zur Nachfrage wird.
const autoStartDelay = Duration(seconds: 10);

/// Damit Tests die Frist verkürzen können, ohne sie wegzudefinieren.
final autoStartDelayProvider = Provider<Duration>((_) => autoStartDelay);

sealed class TranscriptionRunState {
  const TranscriptionRunState();
}

/// Kein Lauf, kein Ergebnis zu melden.
final class TranscriptionIdle extends TranscriptionRunState {
  const TranscriptionIdle();
}

/// Eine Aufnahme ist beendet, der Lauf beginnt gleich von selbst.
///
/// Ein eigener Zustand und keine Snackbar auf der Aufnahmeseite: Wer nach dem
/// Stoppen sofort weiterblättert, nähme die Frist sonst mit ins Nichts —
/// derselbe Fehler wie in M9, eine Ebene früher.
final class TranscriptionScheduled extends TranscriptionRunState {
  const TranscriptionScheduled({required this.startsAt, required this.recording});

  final DateTime startsAt;

  /// Die Aufnahme, deren Ende den Start ausgelöst hat. Reine Anzeige — der
  /// Lauf selbst arbeitet ohnehin alle offenen Segmente ab.
  final RecordingId recording;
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
  Timer? _countdown;

  /// Während des Laufs kam ein weiterer Startwunsch. Schließt das Zeitfenster
  /// zwischen der letzten Nachschau und dem Ende des Durchgangs: Ein Segment,
  /// das genau dazwischen fertig wird, bliebe sonst bis zum nächsten Mal liegen.
  bool _followUp = false;

  @override
  TranscriptionRunState build() {
    ref.onDispose(() => _countdown?.cancel());
    return const TranscriptionIdle();
  }

  bool get isRunning => state is TranscriptionRunning;

  /// Meldet eine beendete Aufnahme an — der Lauf beginnt nach [autoStartDelay]
  /// von selbst.
  ///
  /// Läuft bereits einer, wird **nicht** gewartet und nichts angekündigt: Der
  /// laufende Durchgang sammelt die neuen Segmente selbst ein (siehe [start]).
  /// Genau das ist der Fall „zweite Aufnahme beendet, während die erste noch
  /// transkribiert wird".
  void scheduleAfterRecording(RecordingId recording) {
    if (isRunning) {
      _followUp = true;
      return;
    }
    _countdown?.cancel();
    final delay = ref.read(autoStartDelayProvider);
    state = TranscriptionScheduled(
      startsAt: DateTime.now().add(delay),
      recording: recording,
    );
    _countdown = Timer(delay, () {
      _countdown = null;
      start();
    });
  }

  /// „Später": Der angekündigte Lauf beginnt nicht.
  ///
  /// Die Segmente bleiben `pending` und gehen nicht verloren — der nächste
  /// Lauf (von Hand oder nach der nächsten Aufnahme) nimmt sie mit. Aufgeschoben
  /// ist der **Start**, nicht die Arbeit.
  void postpone() {
    _countdown?.cancel();
    _countdown = null;
    if (state is TranscriptionScheduled) state = const TranscriptionIdle();
  }

  /// Startet einen Lauf über **alle** offenen Segmente.
  ///
  /// Arbeitet in Durchgängen: `queue.drain()` liest die offenen Segmente
  /// **einmal** zu Beginn: Was während des Durchgangs fertig wird — etwa die
  /// nächste beendete Aufnahme — wäre sonst erst beim nächsten Mal dran und
  /// bliebe bis dahin unsichtbar. Nach jedem Durchgang wird deshalb nachgesehen
  /// und bei neuer Arbeit weitergemacht.
  ///
  /// Das terminiert: Ein weiterer Durchgang läuft nur für Segmente, die dieser
  /// Lauf noch nicht angefasst hat. Ein dauerhaft scheiterndes Segment steht
  /// zwar wieder auf `pending` (Retry-Politik aus M3), gilt hier aber als
  /// bearbeitet — sonst drehte sich der Lauf endlos um dieselbe kaputte Datei.
  ///
  /// Ein zweiter Start während eines Laufs beginnt keinen zweiten Lauf (die
  /// Modell-Sperre verlangt Sequenz), sondern sichert einen weiteren Durchgang zu.
  Future<void> start() async {
    if (isRunning) {
      _followUp = true;
      return;
    }
    _countdown?.cancel();
    _countdown = null;

    final startedAt = DateTime.now();
    final segments = ref.read(segmentRepositoryProvider);
    final processed = <SegmentRunDiagnosis>[];
    final handled = <String>{};
    var reclaimed = 0;
    var transcribed = 0;
    var failed = 0;
    var deadLettered = 0;
    AppError? error;

    while (true) {
      _followUp = false;
      final open = (await segments.pending()).fold((l) => l, (_) => <Segment>[]);
      state = TranscriptionRunning(startedAt: startedAt, queued: open.length);

      final outcome = await ref.read(runTranscriptionProvider)();
      if (outcome case Err(error: final failure)) {
        error = failure;
        break;
      }
      final r = outcome.valueOrNull!;
      reclaimed += r.reclaimed;
      transcribed += r.transcribed;
      failed += r.failed;
      deadLettered += r.deadLettered;
      processed.addAll(r.processed);
      handled.addAll(r.processed.map((d) => d.segmentId.value));

      // Erst auffrischen, dann weiter — sonst könnte eine Seite auf die
      // Fertig-Meldung reagieren und dabei noch das alte Transkript lesen.
      for (final id in r.affectedRecordings) {
        ref.invalidate(transcriptProvider(id));
      }

      final still = (await segments.pending()).fold((l) => l, (_) => <Segment>[]);
      final fresh = still.where((s) => !handled.contains(s.id.value));
      if (fresh.isEmpty && !_followUp) break;
    }

    state = TranscriptionFinished(
      startedAt: startedAt,
      finishedAt: DateTime.now(),
      result: error != null
          ? null
          : QueueRunResult(
              reclaimed: reclaimed,
              transcribed: transcribed,
              failed: failed,
              deadLettered: deadLettered,
              processed: processed,
            ),
      error: error,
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
