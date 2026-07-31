/// Seite: Transkript lesen, anhören, durchsuchen, zusammenfassen (M4 + M5 + M6).
library;

import 'dart:async';

import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio_player.dart';
import 'di.dart';
import 'diagnostics_view.dart';
import 'search_view.dart';
import 'summary_view.dart';
import 'transcript_view.dart';
import 'transcription_run.dart';
import 'transcription_run_view.dart';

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

  bool _diagnosticsOpen = false;

  // --- Zusammenfassung (M6, seit M7 gespeichert) ---
  bool _summaryOpen = false;
  bool _summarizing = false;

  /// Die zuletzt geladene oder erzeugte Zusammenfassung. Ein erneuter Lauf
  /// kostet auf dem FLOOR Minuten — seit M7 überlebt das Ergebnis sogar den
  /// Programmstart, weil es mit seinen Belegen in der Datenbank liegt.
  Summary? _summary;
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

  /// Zeigt die Zusammenfassung — gespeicherte zuerst, sonst neuer Lauf.
  Future<void> _toggleSummary() async {
    if (_summarizing) return;
    if (_summaryOpen) {
      setState(() => _summaryOpen = false);
      return;
    }
    if (_summary != null) {
      setState(() {
        _summaryOpen = true;
        _searchOpen = false;
      });
      return;
    }

    // Vor dem Modelllauf nachsehen, ob schon eine vorliegt: Ein 7B-Lauf für
    // ein Ergebnis, das bereits in der Datenbank steht, wäre pure Wartezeit.
    Summary? stored;
    try {
      stored = await ref.read(storedSummaryProvider(widget.recordingId).future);
    } catch (_) {
      // Kein gespeichertes Ergebnis lesbar — dann eben neu rechnen.
      stored = null;
    }
    if (!mounted) return;
    if (stored != null) {
      setState(() {
        _summary = stored;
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

    final result = await ref.read(runSummaryProvider)(widget.recordingId);
    if (!mounted) return;
    setState(() {
      _summarizing = false;
      _summary = result.fold((s) => s, (_) => null);
      _summaryError = result.fold((_) => null, (e) => e.userMessage);
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(transcriptProvider(widget.recordingId));
    final running = ref.watch(transcriptionRunProvider) is TranscriptionRunning;

    final sentences = async.valueOrNull?.sentences ?? const <TranscriptSentence>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(switch ((_searchOpen, _summaryOpen, _diagnosticsOpen)) {
          (true, _, _) => 'Suche',
          (_, true, _) => 'Zusammenfassung',
          (_, _, true) => 'Diagnose',
          _ => 'Transkript',
        }),
        actions: [
          const TranscriptionRunIndicator(),
          IconButton(
            key: const Key('toggle-diagnostics'),
            tooltip: _diagnosticsOpen
                ? 'Zurück zum Transkript'
                : 'Diagnose: was ist bei der Transkription angekommen?',
            icon: Icon(_diagnosticsOpen
                ? Icons.notes
                : Icons.query_stats_outlined),
            onPressed: () => setState(() {
              _diagnosticsOpen = !_diagnosticsOpen;
              if (_diagnosticsOpen) {
                _searchOpen = false;
                _summaryOpen = false;
              }
            }),
          ),
          IconButton(
            key: const Key('toggle-summary'),
            tooltip: _summaryOpen ? 'Zurück zum Transkript' : 'Zusammenfassen',
            icon: Icon(_summaryOpen ? Icons.notes : Icons.auto_awesome),
            onPressed: sentences.isEmpty ? null : _toggleSummary,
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
            // Der Knopf stößt nur an. Weder das Warten noch das Auffrischen
            // hängt an dieser Seite — beides macht der Controller, der den
            // Seitenwechsel überlebt.
            onPressed: running
                ? null
                : () => ref.read(transcriptionRunProvider.notifier).start(),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Fehler: $e')),
        data: (data) {
          final player = ref.read(audioPlayerProvider)..locator = data.locator;

          // Vor dem Transkript geprüft: Die Diagnose ist gerade dann gefragt,
          // wenn das Transkript leer ist.
          if (_diagnosticsOpen) {
            return DiagnosticsPanel(recordingId: widget.recordingId);
          }

          if (_summaryOpen) {
            if (_summarizing) return const _SummaryProgress();
            if (_summaryError != null) {
              return Center(child: Text('Zusammenfassung: $_summaryError'));
            }
            final summary = _summary!;
            return SummaryView(
              result: summary.result,
              // Die im Parser erkannten Fehlstellen enden nicht im Datenmodell,
              // sondern werden angezeigt.
              unprocessedSections: summary.gaps,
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

          // Leere Seite **und** laufender Lauf: Ohne diesen Hinweis stünde hier
          // „Noch kein Transkript vorhanden" — was während der Arbeit daran
          // schlicht falsch klingt.
          if (running && data.sentences.isEmpty) {
            return const _TranscriptionRunningHint();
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

class _TranscriptionRunningHint extends StatelessWidget {
  const _TranscriptionRunningHint();

  @override
  Widget build(BuildContext context) => const Center(
        key: Key('transcription-running-hint'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Transkription läuft — Whisper arbeitet auf der CPU. Bei '
                'längeren Aufnahmen dauert das viele Minuten.\n\n'
                'Du kannst währenddessen woanders hingehen: Der Lauf läuft '
                'weiter, oben in der Leiste siehst du ihn.',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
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
