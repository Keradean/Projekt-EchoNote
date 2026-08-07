/// REAL-LAUF: Sagt ein **echtes** 7B unter Grammatikzwang „ich weiß es nicht"?
///
/// Die Unit-Tests prüfen die Mechanik mit einem Skript. Sie können nicht
/// beantworten, was hier zählt: Ob ein echtes Sprachmodell, dem man
/// Fundstellen und eine Frage vorlegt, die diese Fundstellen **nicht**
/// beantworten, tatsächlich die leere Liste liefert — statt etwas
/// Plausibles zu erfinden. Das ist die nutzerseitige Einlösung von „keine
/// Halluzinationen".
///
/// Bewusst **kein** `*_test.dart`: Ein 7B-Lauf auf der CPU dauert Minuten und
/// gehört nicht in `dart test`.
///
/// Aufruf:
/// ```
/// cd packages/ai_engine && dart run test/chat_real_harness.dart
/// ```
library;

// Ein Harness lebt von seiner Ausgabe — hier ist `print` das Ergebnis.
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:echonote_ai_engine/echonote_ai_engine.dart';
import 'package:echonote_domain/echonote_domain.dart';

const _rec = RecordingId('r1');
String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';

TranscriptSentence _s(int i, String text) => TranscriptSentence(
      id: SentenceId('x$i'),
      recordingId: _rec,
      segmentId: const SegmentId('s1'),
      text: text,
      startMs: i * 5000,
      endMs: i * 5000 + 4000,
      confidence: 0.9,
      audioRef: AudioRef(segmentId: const SegmentId('s1'), offsetMs: i * 5000),
    );

/// Ein Abschnitt über Prozesse und Threads — **ohne ein Wort** über Klausuren,
/// Termine oder Noten. Genau daran wird die Ehrlichkeit gemessen.
final _transkript = <TranscriptSentence>[
  _s(0, 'Heute geht es um Prozesse und Threads im Betriebssystem.'),
  _s(1, 'Ein Prozess hat einen eigenen Adressraum.'),
  _s(2, 'Threads teilen sich den Adressraum ihres Prozesses.'),
  _s(3, 'Der Scheduler entscheidet, welcher Thread als naechstes laeuft.'),
  _s(4, 'Beim Zeitscheibenverfahren bekommt jeder Thread ein Quantum.'),
  _s(5, 'Ist das Quantum abgelaufen, wird umgeschaltet.'),
  _s(6, 'Das Umschalten kostet Zeit, weil Register gesichert werden.'),
  _s(7, 'Ein Kontextwechsel umfasst Programmzaehler und Stackpointer.'),
  _s(8, 'Zu viele Wechsel bremsen das System spuerbar aus.'),
  _s(9, 'Damit endet der erste Teil der Vorlesung.'),
];

final class _Transcripts implements TranscriptRepository {
  const _Transcripts();
  @override
  Future<Result<List<TranscriptSentence>>> byRecording(RecordingId r) async =>
      Ok(_transkript);
  @override
  Future<Result<List<SearchHit>>> search(String query) async {
    final q = query.toLowerCase();
    return Ok([
      for (final s in _transkript)
        if (s.text.toLowerCase().contains(q))
          SearchHit(
            sentenceId: s.id,
            recordingId: s.recordingId,
            snippet: s.text,
            audioRef: s.audioRef,
            score: 1,
          ),
    ]);
  }

  @override
  Future<Result<List<TranscriptSentence>>> bySegment(SegmentId s) async =>
      const Ok([]);
  @override
  Future<Result<void>> replaceSegmentSentences(
          SegmentId s, List<TranscriptSentence> x) async =>
      const Ok(null);
  @override
  Future<Result<void>> upsertSentences(List<TranscriptSentence> x) async =>
      const Ok(null);
}

Future<void> main(List<String> args) async {
  final binary = '$_cache/llama.cpp/build/bin/llama-cli';
  final model = '$_cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf';
  for (final p in [binary, model]) {
    if (!File(p).existsSync()) {
      stderr.writeln('Fehlt: $p');
      exit(2);
    }
  }

  final engine = GroundedChatEngine(
    retrieval: const TranscriptRetrieval(transcripts: _Transcripts()),
    runner: LlamaCliRunner(
      LlamaOptions(binaryPath: binary, modelPath: model),
    ),
  );

  // Die Reihenfolge ist Absicht: Zuerst die Fragen, bei denen NICHTS
  // herauskommen darf.
  const fragen = <({String frage, bool beantwortbar, String warum})>[
    (
      frage: 'Wann findet die Klausur statt?',
      beantwortbar: false,
      warum: 'im Transkript steht kein Wort ueber Klausuren oder Termine',
    ),
    (
      frage: 'Wie viele Threads laufen maximal gleichzeitig?',
      beantwortbar: false,
      warum: 'eine Zahl, die nirgends genannt wird — der klassische '
          'Halluzinationsanlass',
    ),
    (
      frage: 'Was ist der Unterschied zwischen Prozess und Thread?',
      beantwortbar: true,
      warum: 'steht woertlich in den Saetzen 2 und 3',
    ),
  ];

  var fehler = 0;
  for (final f in fragen) {
    final start = DateTime.now();
    final r = await engine.ask(question: f.frage, recording: _rec);
    final dauer = DateTime.now().difference(start).inSeconds;

    if (r case Err(:final error)) {
      print('FEHLER bei "${f.frage}": ${error.userMessage}');
      fehler++;
      continue;
    }
    final a = r.valueOrNull!;

    print('\n─────────────────────────────────────────────');
    print('FRAGE: ${f.frage}   (${dauer}s)');
    print('  erwartet: ${f.beantwortbar ? "belegte Antwort" : "KEINE Antwort"} '
        '— ${f.warum}');
    print('  Ausgang: ${a.outcome.name}  '
        '(Fundstellen: ${a.passages}, Treffer: ${a.hits})');
    for (final c in a.claims) {
      print('  ✓ ${c.text}');
      for (final s in c.sources) {
        print('      Beleg ${formatTimestamp(s.startMs)} — „${s.text}"');
      }
    }
    for (final v in a.result.rejected) {
      print('  ✗ verworfen (${v.reason.name}'
          '${v.offendingToken != null ? ", ${v.offendingToken}" : ""}): ${v.text}');
    }

    final ok = f.beantwortbar
        ? a.outcome == ChatOutcome.answered
        : a.outcome != ChatOutcome.answered;
    print(ok ? '  ERGEBNIS: wie erwartet' : '  ERGEBNIS: ABWEICHUNG');
    if (!ok) fehler++;
  }

  print('\n─────────────────────────────────────────────');
  print(fehler == 0
      ? 'Alle Fragen verhielten sich wie erwartet.'
      : '$fehler Abweichung(en) — siehe oben.');
  exit(fehler == 0 ? 0 : 1);
}
