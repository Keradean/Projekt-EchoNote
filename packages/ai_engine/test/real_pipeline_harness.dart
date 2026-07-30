/// M6(b)+(c)-ABNAHME: der Real-Pfad über **mehrere Chunks** (manuell, kein `dart test`).
///
/// Beweist an echtem Vorlesungstranskript und echtem 7B:
/// 1. Die Eingabe läuft wirklich über mehrere Abschnitte.
/// 3. Der Reduce-Schritt läuft an echter Map-Ausgabe durch dasselbe Tor.
/// 4. Die globalen Nummern lösen auf echte Sätze samt Zeitstempel auf.
///
/// **Punkt 2 (Off-by-Chunk) wird bewusst NICHT hier bewiesen.** Bei map-reduce
/// zitiert ein Abschnitts-Anspruch fast immer innerhalb der eigenen Grenze; ein
/// grüner Real-Lauf könnte die cross-chunk-Umrechnung also nie beanspruchen und
/// trotzdem bestehen. Der belastbare Nachweis ist die **deterministische
/// Mutationsprobe** in `summarizer_test.dart`: Wird `toGlobalNumber` auf die
/// Identität gesetzt, werden beide Off-by-Chunk-Tests rot.
///
/// Was dieser Lauf zur Umrechnung dennoch beisteuert: Er prüft, dass jeder
/// aufgelöste Beleg **im Bereich seines eigenen Abschnitts** liegt. Das ist
/// unabhängig vom Zitierverhalten des Modells und würde bei fehlender Umrechnung
/// scheitern, weil Belege späterer Abschnitte im ersten landeten.
///
/// Läuft unter `withModel(llm)`; Whisper ist vorher entladen.
///
/// Aufruf: `dart run test/real_pipeline_harness.dart SAETZE.txt [MAX_SAETZE] [CHUNK_ZEICHEN]`
library;

import 'dart:io';

import 'package:echonote_ai_engine/echonote_ai_engine.dart';
import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_model_manager/echonote_model_manager.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';

Future<void> main(List<String> args) async {
  final maxSentences = args.length > 1 ? int.parse(args[1]) : 250;
  // Chunkgröße explizit, nicht versteckt: Sie bestimmt, ob das Chunking
  // überhaupt beansprucht wird.
  final chunkChars = args.length > 2 ? int.parse(args[2]) : 6000;

  // --- Echtes Transkript als Sätze mit echter Zeitachse ---
  final sentences = <TranscriptSentence>[];
  var i = 0;
  for (final line in await File(args[0]).readAsLines()) {
    final t = line.trim();
    if (t.isEmpty) continue;
    if (i >= maxSentences) break;
    i++;
    sentences.add(TranscriptSentence(
      id: SentenceId('x$i'),
      recordingId: const RecordingId('r1'),
      segmentId: SegmentId('seg${(i - 1) ~/ 60 + 1}'),
      text: t,
      startMs: i * 6000,
      endMs: i * 6000 + 5500,
      confidence: 0.92,
      audioRef: AudioRef(
        segmentId: SegmentId('seg${(i - 1) ~/ 60 + 1}'),
        offsetMs: ((i - 1) % 60) * 6000,
      ),
    ));
  }
  stdout.writeln('Transkript: ${sentences.length} echte Sätze, '
      'Chunkgröße $chunkChars Zeichen');

  final summarizer = GroundedSummarizer(
    runner: LlamaCliRunner(LlamaOptions(
      binaryPath: '$_cache/llama.cpp/build/bin/llama-cli',
      modelPath: '$_cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf',
    )),
    chunker: TranscriptChunker(maxCharsPerChunk: chunkChars),
  );

  // Punkt: sequenzielles Laden. Whisper darf hier nicht resident sein.
  final manager = SequentialModelManager();
  await manager.unload(ModelKind.whisper);

  final started = DateTime.now();
  final runResult = await manager.withModel(
    ModelKind.llm,
    () => summarizer.summarize(sentences),
  );
  final elapsed = DateTime.now().difference(started);

  if (runResult.isErr) {
    stdout.writeln('Lauf fehlgeschlagen.');
    exit(1);
  }
  final run = runResult.valueOrNull!;

  // =========================================================================
  stdout.writeln('\n=== KENNZAHLEN (Laufzeit ${elapsed.inSeconds}s) ===');
  stdout.writeln('Abschnitte:            ${run.chunkCount}');
  stdout.writeln('MAP    erzeugt/ange./verw.: ${run.mapClaimsTotal} / '
      '${run.mapAccepted} / ${run.mapRejected}'
      '   Quote ${(run.mapRejectionRate * 100).toStringAsFixed(1)} %');
  stdout.writeln('REDUCE erzeugt/ange./verw.: ${run.reduceClaimsTotal} / '
      '${run.reduceAccepted} / ${run.reduceRejected}'
      '   Quote ${(run.reduceRejectionRate * 100).toStringAsFixed(1)} %');
  if (run.usedMapFallback) {
    stdout.writeln('HINWEIS: Verdichtung fiel zusammen -> ausgeliefert wurde '
        'das geprüfte Map-Zwischenergebnis.');
  }
  stdout.writeln('Endergebnis: ${run.result.accepted.length} Aussagen, '
      'Gesamtquote ${(run.result.rejectionRate * 100).toStringAsFixed(1)} %, '
      'abgelehnt=${run.result.summaryRejected}');
  stdout.writeln('Modell nach dem Lauf entladen: ${manager.active == null}');

  // --- 1) Läuft die Eingabe wirklich über mehrere Abschnitte? ---
  final multiChunk = run.chunkCount > 1;
  stdout.writeln('\n=== 1) MEHRERE ABSCHNITTE ===');
  stdout.writeln(multiChunk
      ? '✓ ${run.chunkCount} Abschnitte — Chunking wird beansprucht'
      : '✗ nur ${run.chunkCount} Abschnitt — Chunking NICHT geprüft');

  // --- 2) Globale Auflösung: Belege liegen im eigenen Abschnitt ---
  stdout.writeln('\n=== 2) GLOBALE ID-UMRECHNUNG ===');
  for (final c in run.contributions) {
    if (!c.processed) {
      stdout.writeln('Abschnitt ${c.chunkIndex + 1}: '
          'Sätze ${c.globalFirstNumber}–${c.globalLastNumber} · '
          '✗ NICHT VERARBEITET (${c.failureReason}) — Inhalt fehlt');
      continue;
    }
    final sample = c.resolvedSourceNumbers.take(6).join(', ');
    stdout.writeln('Abschnitt ${c.chunkIndex + 1}: '
        'Sätze ${c.globalFirstNumber}–${c.globalLastNumber} · '
        'angenommen ${c.accepted}, verworfen ${c.rejected} · '
        'Belege [$sample]${c.sourcesWithinChunk ? ' ✓' : '  ✗ AUSSERHALB'}');
  }
  if (run.isIncomplete) {
    stdout.writeln('⚠ UNVOLLSTÄNDIG: ${run.failedChunks.length} Abschnitt(e) '
        'nicht verarbeitet — die Zusammenfassung deckt nicht die ganze Aufnahme ab.');
  }
  // Deterministisch und unabhängig vom Zitierverhalten des Modells: Jeder Beleg
  // muss im Bereich SEINES Abschnitts liegen. Ohne Umrechnung landeten die
  // Belege späterer Abschnitte im ersten — das fiele hier auf.
  final allWithin = run.allSourcesWithinOwnChunk;
  stdout.writeln(allWithin
      ? '✓ jeder Beleg liegt im Bereich seines eigenen Abschnitts'
      : '✗ Beleg außerhalb des eigenen Abschnitts — Umrechnung fehlerhaft');
  final firstChunkEnd =
      run.contributions.isEmpty ? 0 : run.contributions.first.globalLastNumber;
  final beyondFirst = run.contributions
      .skip(1)
      .expand((c) => c.resolvedSourceNumbers)
      .where((n) => n > firstChunkEnd)
      .length;
  stdout.writeln('ℹ $beyondFirst Belege jenseits von Satz $firstChunkEnd '
      '(nachrichtlich — der belastbare Off-by-Chunk-Nachweis ist die '
      'Mutationsprobe in summarizer_test.dart, nicht dieser Lauf)');

  // --- 3) Reduce an echter Map-Ausgabe durchs Tor ---
  stdout.writeln('\n=== 3) REDUCE DURCHS TOR ===');
  final reduceRan = run.reduceClaimsTotal > 0 || run.chunkCount > 1;
  stdout.writeln(reduceRan
      ? '✓ Verdichtung lief an echter Map-Ausgabe und wurde geprüft '
          '(${run.reduceClaimsTotal} erzeugt, ${run.reduceRejected} verworfen)'
      : '✗ kein Reduce-Schritt');
  // Warnschwelle: hohe Reduce-Quote heißt NICHT „Tor gut", sondern
  // „Verdichtung erfindet" — dann ist der Reduce nachzubessern.
  if (run.reduceRejectionRate > 0.3) {
    stdout.writeln('⚠ Reduce-Quote '
        '${(run.reduceRejectionRate * 100).toStringAsFixed(1)} % > 30 % — '
        'die Verdichtung erfindet zu viel; Prompt/Chunkgröße nachbessern, '
        'NICHT als „Tor funktioniert" abhaken.');
  }

  // --- Diagnose: WAS wurde verworfen und warum? ---
  stdout.writeln('\n=== DIAGNOSE: VERWORFENE AUSSAGEN ===');
  if (run.result.rejected.isEmpty) {
    stdout.writeln('(im Endergebnis keine)');
  }
  for (final r in run.result.rejected) {
    stdout.writeln('[${r.reason.name}'
        '${r.offendingToken != null ? ', "${r.offendingToken}"' : ''}] ${r.text}');
  }

  // --- 4) Auflösung auf echte Sätze + Zeitstempel ---
  stdout.writeln('\n=== 4) BELEGE → ECHTE SÄTZE + ZEITSTEMPEL ===');
  for (final claim in run.result.accepted.take(5)) {
    stdout.writeln('• ${claim.text}');
    for (final src in claim.sources.take(2)) {
      final idx = sentences.indexOf(src) + 1;
      final ts = Duration(milliseconds: src.startMs);
      final mm = (ts.inMinutes % 60).toString().padLeft(2, '0');
      final ss = (ts.inSeconds % 60).toString().padLeft(2, '0');
      stdout.writeln('    ↳ Satz $idx @ 00:$mm:$ss '
          '(${src.audioRef.segmentId.value} +${src.audioRef.offsetMs}ms)');
      stdout.writeln('      "${src.text.length > 68 ? '${src.text.substring(0, 68)}…' : src.text}"');
    }
  }

  final ok = multiChunk &&
      !run.isIncomplete &&
      allWithin &&
      reduceRan &&
      !run.result.summaryRejected;
  stdout.writeln('\n>>> ${ok ? 'BESTANDEN' : 'DURCHGEFALLEN'} <<<');
  exit(ok ? 0 : 1);
}
