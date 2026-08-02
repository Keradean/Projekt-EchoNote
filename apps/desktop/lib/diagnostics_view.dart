/// Diagnose-Panel (Punkt 3): was tatsächlich passiert ist, in Zahlen.
///
/// Kein Debug-Fenster, sondern die Antwort auf eine Frage, die sich beim
/// Benutzen wirklich stellt: „Warum ist da so wenig Text?" Die Anzeige
/// beantwortet sie mit Messwerten — und **ändert nichts**.
library;

import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_transcription/echonote_transcription.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'di.dart';
import 'diagnostics.dart';
import 'transcription_run.dart';

class DiagnosticsPanel extends ConsumerWidget {
  const DiagnosticsPanel({super.key, required this.recordingId});
  final RecordingId recordingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(transcriptionDiagnosisProvider(recordingId));
    final run = ref.watch(transcriptionRunProvider);
    final profil = ref.watch(runtimeProfileProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Diagnose nicht lesbar: $e')),
      data: (d) => ListView(
        key: const Key('diagnostics-panel'),
        padding: const EdgeInsets.all(16),
        children: [
          _Section(
            title: 'Segmente',
            rows: [
              ('hineingegangen', '${d.segments}'),
              ('transkribiert', '${d.transcribed}'),
              if (d.pending > 0) ('offen', '${d.pending}'),
              if (d.inProgress > 0) ('in Arbeit', '${d.inProgress}'),
              if (d.failed > 0) ('gescheitert', '${d.failed}'),
              (
                'davon ohne erkannte Sprache',
                '${d.withoutSpeech}',
              ),
            ],
          ),
          _Section(
            title: 'Audio und erkannte Sprache',
            rows: [
              ('Aufnahmelänge', formatTimestamp(d.audioMs)),
              (
                'als Sprache erkannt',
                '${formatTimestamp(d.speechMs)} '
                    '(${(d.speechRatio * 100).round()} %)',
              ),
              ('Sätze', '${d.sentences}'),
              ('davon unsicher markiert', '${d.uncertain}'),
            ],
          ),
          if (d.speechSuspiciouslyLow) const _VadHint(),
          _Section(
            title: 'Modell und Fehler',
            rows: [
              (
                'Modell',
                d.models.isEmpty ? 'noch nichts transkribiert' : d.models.join(', ')
              ),
              // Worauf gerechnet wird, gehört neben das Modell: Ohne diese
              // Zeile ist eine überraschende Laufzeit nicht einzuordnen — und
              // eine FLOOR-Messung nicht von einer GPU-Messung zu unterscheiden.
              ('Gerechnet auf', '${profil.label} — ${profil.reason}'),
              ('Fehlversuche', '${d.attempts}'),
              if (d.failed > 0)
                ('endgültig gescheitert', '${d.failed} Segment(e)'),
            ],
          ),
          if (run is TranscriptionFinished) _LastRun(run: run, recordingId: recordingId),
        ],
      ),
    );
  }
}

/// Der Hinweis nennt die Messung und **beide** Fehlerrichtungen.
///
/// Eine Anzeige, die nur „VAD zu scharf" sagt, lädt dazu ein, die Schwelle
/// blind zu lockern — und tauscht damit weggefiltertes Flüstern gegen
/// Phantomtext auf Stille ein, gegen den das VAD in M3 überhaupt eingebaut
/// wurde.
class _VadHint extends StatelessWidget {
  const _VadHint();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: const Key('diagnostics-vad-warning'),
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.graphic_eq, color: scheme.onErrorContainer),
              const SizedBox(width: 8),
              Text('Auffällig wenig Sprache erkannt',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: scheme.onErrorContainer)),
            ]),
            const SizedBox(height: 8),
            Text(
              'Der größte Teil der Aufnahme kam nicht als Sprache an. Bei leise '
              'aufgenommenem Material (weit unter −50 dB) filtert die '
              'Sprach­erkennung zu viel weg.\n\n'
              'Der zuverlässigste Hebel ist die Aufnahme selbst: näher ans '
              'Mikrofon, Eingangspegel höher. Die Filterschwelle zu lockern, '
              'holt zwar Leises zurück, lässt aber auch Text auf Stille wieder '
              'zu — genau dagegen wurde sie eingebaut.',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ],
        ),
      ),
    );
  }
}

class _LastRun extends StatelessWidget {
  const _LastRun({required this.run, required this.recordingId});
  final TranscriptionFinished run;
  final RecordingId recordingId;

  @override
  Widget build(BuildContext context) {
    final error = run.error;
    final mine = run.result?.processed
            .where((d) => d.recordingId == recordingId)
            .toList() ??
        const <SegmentRunDiagnosis>[];

    return _Section(
      title: 'Letzter Lauf',
      rows: [
        ('Dauer', formatTimestamp(run.duration.inMilliseconds)),
        if (error != null) ('Ergebnis', 'fehlgeschlagen: ${error.userMessage}'),
        if (run.result case final r?) ...[
          ('Segmente in diesem Lauf', '${r.processed.length}'),
          ('davon diese Aufnahme', '${mine.length}'),
          ('transkribiert', '${r.transcribed}'),
          if (r.failed > 0) ('Fehler', '${r.failed}'),
          if (r.deadLettered > 0) ('aufgegeben', '${r.deadLettered}'),
        ],
        for (final d in mine)
          (
            d.segmentId.value,
            d.ok
                ? '${d.sentences} Sätze · ${(d.speechRatio * 100).round()} % Sprache'
                : 'Fehler: ${d.error}',
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});
  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(label)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(value,
                          style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()])),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
