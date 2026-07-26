/// Seite: Transkript lesen, anhören, durchsuchen (M4 + M5).
library;

import 'dart:async';

import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio_player.dart';
import 'di.dart';
import 'search_view.dart';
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

  /// Springt zum Treffer — **derselbe** Pfad wie der Klick im Transkript.
  Future<void> _jumpToHit(
    SearchHit hit,
    List<TranscriptSentence> sentences,
    SegmentAudioPlayer player,
  ) async {
    final sentence = sentences.where((s) => s.id == hit.sentenceId).firstOrNull;
    if (sentence == null) return;
    setState(() {
      _currentId = sentence.id;
      _searchOpen = false;
    });
    await player.jumpToSentence(sentence);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(transcriptProvider(widget.recordingId));

    return Scaffold(
      appBar: AppBar(
        title: Text(_searchOpen ? 'Suche' : 'Transkript'),
        actions: [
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
            onJump: (sentence) async {
              setState(() => _currentId = sentence.id);
              await player.jumpToSentence(sentence);
            },
          );
        },
      ),
    );
  }
}
