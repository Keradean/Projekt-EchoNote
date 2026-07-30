/// Anzeige einer belegten Zusammenfassung (M6).
///
/// Gestaltungsregel: **Die Oberfläche darf nicht mehr Sicherheit versprechen, als
/// das Tor liefert.** Die Deckungsprüfung vergleicht Wortlaut, nicht Bedeutung —
/// ein eingefügtes „nicht" käme durch. Diese Grenze steht deshalb **an der
/// Zusammenfassung selbst**, nicht nur in der Architekturdokumentation. Der
/// Hinweis ist bewusst leise, aber vorhanden: Er soll nicht alarmieren, sondern
/// die Zusage ehrlich halten.
library;

import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';

import 'transcript_view.dart' show formatTimestamp;

class SummaryView extends StatelessWidget {
  const SummaryView({
    super.key,
    required this.result,
    required this.onJumpToSource,
    this.unprocessedSections = const [],
  });

  final GroundingResult result;
  final void Function(TranscriptSentence source) onJumpToSource;

  /// Abschnitte der Aufnahme, die **nicht** in dieser Zusammenfassung stecken.
  ///
  /// Nicht leer heißt: unvollständig — und das muss der Nutzer sehen. Die
  /// Erkennung im Parser (M6b) wäre sonst folgenlos, der stille Verlust nur vom
  /// Modell in die Oberfläche verschoben.
  final List<UnprocessedSection> unprocessedSections;

  @override
  Widget build(BuildContext context) {
    // Bei einer abgelehnten Zusammenfassung wird gar nichts angezeigt — dann
    // kann auch nichts fälschlich als vollständig gelten, und der Hinweis auf
    // Fehlstellen entfällt zu Recht.
    if (result.summaryRejected) {
      return _RejectedNotice(result: result);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (unprocessedSections.isNotEmpty)
          _IncompleteBanner(sections: unprocessedSections),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              for (final claim in result.accepted)
                _ClaimTile(claim: claim, onJumpToSource: onJumpToSource),
              if (result.rejected.isNotEmpty) _DiscardedNotice(result: result),
              _DisclosureFooter(text: result.disclosure),
            ],
          ),
        ),
      ],
    );
  }
}

/// Die Zusammenfassung deckt nicht die ganze Aufnahme ab.
///
/// Bewusst so laut wie das Unsicherheits-Banner im Transkript: Fehlender
/// belegter Inhalt ist das Spiegelbild der Halluzination. Eine Zusammenfassung,
/// der ein Abschnitt fehlt, sieht vollständig aus — nur der Hinweis verhindert,
/// dass sie als vollständig gelesen wird.
class _IncompleteBanner extends StatelessWidget {
  const _IncompleteBanner({required this.sections});
  final List<UnprocessedSection> sections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final n = sections.length;
    final ranges = sections
        .map((s) => 'Satz ${s.firstSentenceNumber}–${s.lastSentenceNumber}')
        .join(', ');

    return Container(
      key: const Key('summary-incomplete'),
      width: double.infinity,
      color: scheme.errorContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.report_gmailerrorred, color: scheme.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Unvollständig: $n ${n == 1 ? 'Abschnitt' : 'Abschnitte'} '
                  'der Aufnahme fehlen in dieser Zusammenfassung.',
                  style: TextStyle(
                    color: scheme.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Betroffen: $ranges. Was hier steht, ist belegt — aber es ist '
                  'nicht die ganze Aufnahme. Bitte diese Stellen im Transkript '
                  'selbst lesen.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: scheme.onErrorContainer),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Die Zusammenfassung als Ganzes war nicht belegbar.
class _RejectedNotice extends StatelessWidget {
  const _RejectedNotice({required this.result});
  final GroundingResult result;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = (result.rejectionRate * 100).round();
    return Center(
      key: const Key('summary-rejected'),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.block, size: 48, color: scheme.error),
            const SizedBox(height: 16),
            Text(
              'Zusammenfassung verworfen',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: scheme.error, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '$percent % der Aussagen ließen sich nicht am Transkript belegen. '
              'Ein Ergebnis, das nur noch aus dem belegbaren Rest besteht, sähe '
              'vollständig aus, wäre es aber nicht — deshalb wird es gar nicht '
              'erst angezeigt.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Eine belegte Aussage. Klick springt zum Quellsatz.
class _ClaimTile extends StatelessWidget {
  const _ClaimTile({required this.claim, required this.onJumpToSource});

  final GroundedClaim claim;
  final void Function(TranscriptSentence source) onJumpToSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3, right: 8),
                child: Icon(
                  claim.isUncertain
                      ? Icons.error_outline
                      : Icons.check_circle_outline,
                  size: 18,
                  color: claim.isUncertain ? scheme.error : scheme.primary,
                ),
              ),
              Expanded(
                child: Text(claim.text, style: theme.textTheme.bodyMedium),
              ),
            ],
          ),
          if (claim.isUncertain)
            Padding(
              padding: const EdgeInsets.only(left: 26, top: 4),
              child: Text(
                'Stützt sich auf eine unsicher erkannte Passage — bitte am '
                'Original prüfen.',
                style: theme.textTheme.labelSmall?.copyWith(color: scheme.error),
              ),
            ),
          // Belege: jeder Quellsatz ist anklickbar (M4-Sprungpfad).
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final source in claim.sources)
                  ActionChip(
                    key: Key('source-${source.id.value}'),
                    avatar: const Icon(Icons.play_arrow, size: 16),
                    label: Text(formatTimestamp(source.startMs)),
                    onPressed: () => onJumpToSource(source),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Verworfene Aussagen werden gezählt und bleiben einsehbar — nicht heimlich weg.
class _DiscardedNotice extends StatelessWidget {
  const _DiscardedNotice({required this.result});
  final GroundingResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = result.rejected.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: ExpansionTile(
        key: const Key('discarded-claims'),
        leading: const Icon(Icons.filter_alt_outlined),
        title: Text(
          '$n ${n == 1 ? 'Aussage wurde' : 'Aussagen wurden'} verworfen, '
          'weil sie sich nicht belegen ließen',
          style: theme.textTheme.bodySmall,
        ),
        children: [
          for (final r in result.rejected)
            ListTile(
              dense: true,
              title: Text(r.text, style: theme.textTheme.bodySmall),
              subtitle: Text(
                switch (r.reason) {
                  RejectionReason.unsupportedFact =>
                    'Angabe „${r.offendingToken}" kommt in den Quellsätzen nicht vor',
                  RejectionReason.invalidReference =>
                    'Kein gültiger Quellsatz angegeben',
                  RejectionReason.insufficientCoverage =>
                    'Inhalt nicht durch die angegebenen Sätze gedeckt',
                },
                style: theme.textTheme.labelSmall,
              ),
            ),
        ],
      ),
    );
  }
}

/// Der Hinweis auf die tatsächliche Prüftiefe — leise, aber immer vorhanden.
class _DisclosureFooter extends StatelessWidget {
  const _DisclosureFooter({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline,
              size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              key: const Key('grounding-disclosure'),
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
