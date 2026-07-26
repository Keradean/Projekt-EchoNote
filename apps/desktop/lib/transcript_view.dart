/// Transkript-Ansicht mit Sprung zur Audiostelle und Unsicherheits-Markierung (M4).
///
/// Gestaltungsregel für unsichere Stellen: Sie müssen **auffallen**, nicht dezent
/// sein. Die Markierung ist die nutzerseitige Einlösung des Versprechens „keine
/// Halluzinationen" — eine graue Kleinigkeit, die man überliest, würde genau das
/// unterlaufen. Deshalb: Warnfarbe, farbige Kante, Icon, Klartext-Label und der
/// Zeitstempel im geforderten Format `[Unklare Passage HH:MM:SS]`.
library;

import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';

String formatTimestamp(int ms) {
  final d = Duration(milliseconds: ms);
  final h = d.inHours.toString().padLeft(2, '0');
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

/// Kennzeichnung einer unsicheren Passage im geforderten Format (Kap. 11).
String uncertainMarker(int startMs) =>
    '[Unklare Passage ${formatTimestamp(startMs)}]';

class TranscriptView extends StatelessWidget {
  const TranscriptView({
    super.key,
    required this.sentences,
    required this.onJump,
    this.currentSentenceId,
  });

  final List<TranscriptSentence> sentences;
  final void Function(TranscriptSentence sentence) onJump;
  final SentenceId? currentSentenceId;

  @override
  Widget build(BuildContext context) {
    if (sentences.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('Noch kein Transkript vorhanden.'),
        ),
      );
    }
    final uncertainCount = sentences.where((s) => s.isUncertain).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (uncertainCount > 0) _UncertaintyBanner(count: uncertainCount),
        Expanded(
          child: ListView.builder(
            itemCount: sentences.length,
            itemBuilder: (context, i) => SentenceTile(
              sentence: sentences[i],
              isCurrent: sentences[i].id == currentSentenceId,
              onTap: () => onJump(sentences[i]),
            ),
          ),
        ),
      ],
    );
  }
}

/// Zusammenfassender Hinweis über der Liste — Unsicherheit ist nicht versteckt.
class _UncertaintyBanner extends StatelessWidget {
  const _UncertaintyBanner({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('uncertainty-banner'),
      width: double.infinity,
      color: scheme.errorContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: scheme.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$count unsichere ${count == 1 ? 'Stelle' : 'Stellen'} — '
              'bitte am Original prüfen. Diese Passagen wurden nicht sicher '
              'erkannt und sind nicht ergänzt worden.',
              style: TextStyle(
                color: scheme.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ein Transkriptsatz. Klick springt zur Originalstelle.
class SentenceTile extends StatelessWidget {
  const SentenceTile({
    super.key,
    required this.sentence,
    required this.onTap,
    this.isCurrent = false,
  });

  final TranscriptSentence sentence;
  final VoidCallback onTap;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final uncertain = sentence.isUncertain;

    return InkWell(
      key: Key('sentence-${sentence.id.value}'),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          // Unsichere Sätze bekommen Warnfläche + kräftige linke Kante.
          color: uncertain
              ? scheme.errorContainer.withValues(alpha: 0.45)
              : (isCurrent ? scheme.primaryContainer : null),
          border: Border(
            left: BorderSide(
              width: uncertain ? 6 : (isCurrent ? 6 : 0),
              color: uncertain
                  ? scheme.error
                  : (isCurrent ? scheme.primary : Colors.transparent),
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Zeitstempel + Sprung-Hinweis. Feste Breite für die Ausrichtung
            // der Spalte, aber der Text ist `Flexible` — sonst läuft die Zeile
            // bei größerer Systemschrift aus der Spalte heraus.
            SizedBox(
              width: 100,
              child: Row(
                children: [
                  Icon(Icons.play_circle_outline,
                      size: 18, color: scheme.primary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      formatTimestamp(sentence.startMs),
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      softWrap: false,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (uncertain) ...[
                    Row(
                      children: [
                        Icon(Icons.error_outline,
                            size: 16, color: scheme.error),
                        const SizedBox(width: 6),
                        Text(
                          uncertainMarker(sentence.startMs),
                          key: Key('uncertain-marker-${sentence.id.value}'),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.error,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Sicherheit ${(sentence.confidence * 100).round()} %',
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: scheme.error),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    sentence.text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      // Unsicheres wird NICHT ausgegraut — es soll auffallen.
                      fontStyle: uncertain ? FontStyle.italic : null,
                      decoration: uncertain ? TextDecoration.underline : null,
                      decorationStyle: TextDecorationStyle.wavy,
                      decorationColor: scheme.error,
                    ),
                  ),
                ],
              ),
            ),
            if (sentence.editedByUser)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Tooltip(
                  message: 'Von dir korrigiert',
                  child: Icon(Icons.edit_note,
                      size: 18, color: scheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
