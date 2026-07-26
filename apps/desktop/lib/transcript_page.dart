/// Seite: Transkript einer Aufnahme lesen, anhören, unsichere Stellen prüfen (M4).
library;

import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio_player.dart';
import 'di.dart';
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

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(transcriptProvider(widget.recordingId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transkript'),
        actions: [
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
