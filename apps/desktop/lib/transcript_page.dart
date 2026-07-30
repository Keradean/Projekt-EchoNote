/// Seite: Transkript lesen, anhören, durchsuchen, zusammenfassen (M4 + M5 + M6).
library;

import 'dart:async';

import 'package:echonote_ai_engine/echonote_ai_engine.dart' show SummaryRun;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio_player.dart';
import 'di.dart';
import 'search_view.dart';
import 'summary_view.dart';
import 'transcript_view.dart';

/// Lädt Sätze + Segmente einer Aufnahme und baut daraus den Locator.
final transcriptProvider = FutureProvider.family<
    ({List<TranscriptSentence> sentences, AudioLocator locator}),
    RecordingId>((ref, recordingId) async {
  final sentences = await ref
      .watch(transcriptRepositoryProvider)
      .byRecording(recordingId);
  final segments =
      await ref.watch(segmentRepositoryProvider).byRecording(recordingId);

  return (
    sentences: sentences.fold((s) => s, (_) => <TranscriptSentence>[]),
    locator: AudioLocator(segments.fold((s) => s, (_) => <Segment>[])),
  );
});

final audioPlayerProvider = Provider<SegmentAudioPlayer>((ref) {
  final player = SegmentAudioPlayer();
  ref.onDispose(player.dispose);
  return player;
});

class TranscriptPage extends ConsumerStatefulWidget {
  const TranscriptPage({super.key, required this.recordingId});
  final RecordingId recordingId;

  @override
  ConsumerState<TranscriptPage> createState() => _TranscriptPageState();
}

class _TranscriptPageState extends ConsumerState<TranscriptPage> {
  SentenceId? _currentId;
  bool _searchOpen = false;
  String _query = '';
  List<SearchHit> _hits = const [];
  bool _searching = false;
  Timer? _debounce;

  // --- Zusammenfassung (M6) ---
  bool _summaryOpen = false;
  bool _summarizing = false;

  /// Der letzte Lauf bleibt erhalten: Ein erneutes Öffnen darf das 7B-Modell
  /// nicht noch einmal starten — das kostet auf dem FLOOR Minuten.
  SummaryRun? _summaryRun;
  String? _summaryError;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// Sucht entkoppelt von der Tastatureingabe — sonst liefe pro Tastendruck
  /// eine Abfrage über beide Indizes.
  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      if (value.trim().isEmpty) _hits = const [];
    });
    _debounce?.cancel();
    if (value.trim().isEmpty) return;

    _debounce = Timer(const Duration(milliseconds: 200), () async {
      setState(() => _searching = true);
      final result = await ref.read(transcriptRepositoryProvider).search(value);
      if (!mounted) return;
      setState(() {
        _hits = result.fold((h) => h, (_) => const <SearchHit>[]);
        _searching = false;
      });
    });
  }

  /// **Der einzige Sprungpfad der Seite.**
  ///
  /// Transkript-Klick, Suchtreffer und Beleg einer Zusammenfassung landen hier.
  /// Die Umrechnung Gesamtzeit → Segmentdatei + Offset macht ausschließlich der
  /// `AudioLocator`; eine zweite Sprunglogik für die Zusammenfassung wäre genau
  /// die Stelle, an der die beiden Zeitachsen wieder auseinanderliefen
  /// (Invariante 4).
  Future<void> _jumpTo(
    TranscriptSentence sentence,
    SegmentAudioPlayer player,
  ) async {
    setState(() {
      _currentId = sentence.id;
      // Zurück ins Transkript: Wer einen Beleg prüft, will die Stelle im
      // Zusammenhang sehen und hören, nicht nur die Aussage darüber.
      _searchOpen = false;
      _summaryOpen = false;
    });
    await player.jumpToSentence(sentence);
  }

  Future<void> _jumpToHit(
    SearchHit hit,
    List<TranscriptSentence> sentences,
    SegmentAudioPlayer player,
  ) async {
    final sentence = sentences.where((s) => s.id == hit.sentenceId).firstOrNull;
    if (sentence == null) return;
    await _jumpTo(sentence, player);
  }

  /// Startet den Zusammenfassungslauf — oder zeigt nur den vorhandenen.
  Future<void> _toggleSummary(List<TranscriptSentence> sentences) async {
    if (_summarizing) return;
    if (_summaryOpen) {
      setState(() => _summaryOpen = false);
      return;
    }
    if (_summaryRun != null) {
      setState(() {
        _summaryOpen = true;
        _searchOpen = false;
      });
      return;
    }

    setState(() {
      _summarizing = true;
      _summaryOpen = true;
      _searchOpen = false;
      _summaryError = null;
    });

    final result = await ref.read(runSummaryProvider)(sentences);
    if (!mounted) return;
    setState(() {
      _summarizing = false;
      _summaryRun = result.fold((run) => run, (_) => null);
      _summaryError = result.fold((_) => null, (e) => e.userMessage);
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(transcriptProvider(widget.recordingId));

    final sentences = async.valueOrNull?.sentences ?? const <TranscriptSentence>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(switch ((_searchOpen, _summaryOpen)) {
          (true, _) => 'Suche',
          (_, true) => 'Zusammenfassung',
          _ => 'Transkript',
        }),
        actions: [
          IconButton(
            key: const Key('toggle-summary'),
            tooltip: _summaryOpen ? 'Zurück zum Transkript' : 'Zusammenfassen',
            icon: Icon(_summaryOpen ? Icons.notes : Icons.auto_awesome),
            onPressed:
                sentences.isEmpty ? null : () => _toggleSummary(sentences),
          ),
          IconButton(
            key: const Key('toggle-search'),
            tooltip: _searchOpen ? 'Suche schließen' : 'Suchen',
            icon: Icon(_searchOpen ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searchOpen = !_searchOpen;
              if (!_searchOpen) {
                _query = '';
                _hits = const [];
              }
            }),
          ),
          IconButton(
            key: const Key('run-transcription'),
            tooltip: 'Transkription starten',
            icon: const Icon(Icons.record_voice_over),
            onPressed: () async {
              final run = ref.read(runTranscriptionProvider);
              final messenger = ScaffoldMessenger.of(context);
              messenger.showSnackBar(const SnackBar(
                content: Text('Transkription läuft — Modell wird geladen …'),
              ));
              final r = await run();
              ref.invalidate(transcriptProvider(widget.recordingId));
              messenger.showSnackBar(SnackBar(
                content: Text('Fertig: ${r.transcribed} Segment(e) '
                    'transkribiert, ${r.failed} Fehler.'),
              ));
            },
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Fehler: $e')),
        data: (data) {
          final player = ref.read(audioPlayerProvider)..locator = data.locator;

          if (_summaryOpen) {
            if (_summarizing) return const _SummaryProgress();
            if (_summaryError != null) {
              return Center(child: Text('Zusammenfassung: $_summaryError'));
            }
            final run = _summaryRun!;
            return SummaryView(
              result: run.result,
              // Die im Parser erkannten Fehlstellen enden nicht im Datenmodell,
              // sondern werden angezeigt.
              unprocessedSections: run.unprocessedSections,
              onJumpToSource: (source) => _jumpTo(source, player),
            );
          }

          if (_searchOpen) {
            return SearchPanel(
              query: _query,
              hits: _hits,
              locator: data.locator,
              isSearching: _searching,
              onQueryChanged: _onQueryChanged,
              onHitTapped: (hit) => _jumpToHit(hit, data.sentences, player),
            );
          }

          return TranscriptView(
            sentences: data.sentences,
            currentSentenceId: _currentId,
            onJump: (sentence) => _jumpTo(sentence, player),
          );
        },
      ),
    );
  }
}

/// Der Lauf dauert auf dem FLOOR Minuten — das gehört gesagt, nicht verschwiegen.
class _SummaryProgress extends StatelessWidget {
  const _SummaryProgress();

  @override
  Widget build(BuildContext context) => const Center(
        key: Key('summary-running'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Zusammenfassung läuft — das Sprachmodell wird geladen und '
                'arbeitet auf der CPU. Das dauert je nach Länge der Aufnahme '
                'einige Minuten.',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
}
