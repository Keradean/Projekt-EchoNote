/// Volltextsuche über das Transkript (M5).
///
/// Der Sprung zum Treffer nutzt **denselben** Pfad wie die Transkript-Ansicht
/// (`AudioLocator` + `SegmentAudioPlayer` aus M4). Eine eigene Zeitachsen-Logik
/// hier wäre der sichere Weg zu zwei Sprungverhalten, die subtil auseinanderlaufen.
library;

import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';

import 'transcript_view.dart' show formatTimestamp;

/// Suchfeld mit Treffern; Klick auf einen Treffer springt zur Audiostelle.
class SearchPanel extends StatelessWidget {
  const SearchPanel({
    super.key,
    required this.query,
    required this.hits,
    required this.locator,
    required this.onQueryChanged,
    required this.onHitTapped,
    this.isSearching = false,
  });

  final String query;
  final List<SearchHit> hits;

  /// Wird gebraucht, um die Gesamtzeit eines Treffers anzuzeigen — die
  /// `audioRef` allein ist segment-relativ.
  final AudioLocator locator;

  final ValueChanged<String> onQueryChanged;
  final void Function(SearchHit hit) onHitTapped;
  final bool isSearching;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            key: const Key('search-field'),
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Im Transkript suchen …',
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => onQueryChanged(''),
                    ),
            ),
            onChanged: onQueryChanged,
          ),
        ),
        Expanded(child: _results(context)),
      ],
    );
  }

  Widget _results(BuildContext context) {
    if (query.trim().isEmpty) {
      return const Center(child: Text('Suchbegriff eingeben.'));
    }
    if (isSearching) {
      return const Center(child: CircularProgressIndicator());
    }
    if (hits.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Keine Treffer für „$query".',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: hits.length,
      itemBuilder: (context, i) => SearchHitTile(
        hit: hits[i],
        absoluteMs: locator.toAbsolute(
          AudioLocation(
            segmentId: hits[i].audioRef.segmentId,
            filePath: '',
            offsetMs: hits[i].audioRef.offsetMs,
          ),
        ),
        onTap: () => onHitTapped(hits[i]),
      ),
    );
  }
}

class SearchHitTile extends StatelessWidget {
  const SearchHitTile({
    super.key,
    required this.hit,
    required this.onTap,
    this.absoluteMs,
  });

  final SearchHit hit;
  final VoidCallback onTap;

  /// Position auf der Gesamtzeitachse — null, wenn das Segment fehlt.
  final int? absoluteMs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      key: Key('hit-${hit.sentenceId.value}'),
      onTap: onTap,
      leading: Icon(Icons.play_circle_outline, color: theme.colorScheme.primary),
      title: Text(
        hit.snippet,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium,
      ),
      subtitle: Text(
        absoluteMs == null ? '—' : formatTimestamp(absoluteMs!),
        style: theme.textTheme.bodySmall?.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
