/// Real-Path-Prüfung des Grounding-Tors (M6, manuell — kein Teil von `dart test`).
///
/// Setzt das Tor auf **echte 7B-Ausgabe zu einem echten Vorlesungstranskript** an
/// und führt zusätzlich die adversariale Injektion (V2) sowie den unabhängigen
/// Gesamttranskript-Abgleich (V1) aus.
///
/// Aufruf: `dart test/real_grounding_harness.dart SAETZE.txt CLAIMS.json`
library;

import 'dart:convert';
import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';

Future<void> main(List<String> args) async {
  final sentences = <TranscriptSentence>[];
  var i = 0;
  for (final line in await File(args[0]).readAsLines()) {
    if (line.trim().isEmpty) continue;
    i++;
    sentences.add(TranscriptSentence(
      id: SentenceId('x$i'),
      recordingId: const RecordingId('r1'),
      segmentId: const SegmentId('s1'),
      text: line.trim(),
      startMs: i * 5000,
      endMs: i * 5000 + 4000,
      confidence: 0.9,
      audioRef: AudioRef(segmentId: const SegmentId('s1'), offsetMs: i * 5000),
    ));
  }

  final raw = jsonDecode(await File(args[1]).readAsString())
      as Map<String, dynamic>;
  final claims = [
    for (final a in raw['aussagen'] as List)
      RawClaim(
        text: (a as Map)['text'] as String,
        sourceNumbers: (a['quellen'] as List).map((n) => n as int).toList(),
      ),
  ];

  const gate = GroundingGate();

  // --- Lauf 1: echte Modellausgabe ---
  final result = gate.verify(claims: claims, sentences: sentences);
  stdout.writeln('=== ECHTE 7B-AUSGABE (${sentences.length} Quellsätze) ===');
  stdout.writeln('Aussagen gesamt:     ${result.total}');
  stdout.writeln('angenommen:          ${result.accepted.length}');
  stdout.writeln('verworfen:           ${result.rejected.length}');
  stdout.writeln('Verwerfungsquote:    '
      '${(result.rejectionRate * 100).toStringAsFixed(1)} %');
  stdout.writeln('Unsicherheit geerbt: '
      '${result.accepted.where((c) => c.isUncertain).length}');
  stdout.writeln('Summary abgelehnt:   ${result.summaryRejected}');
  for (final r in result.rejected) {
    stdout.writeln('  verworfen [${r.reason.name}'
        '${r.offendingToken != null ? ', "${r.offendingToken}"' : ''}]: '
        '${r.text.length > 60 ? '${r.text.substring(0, 60)}…' : r.text}');
  }

  // --- Lauf 2 (V2): adversariale Injektion in die ECHTE Ausgabe ---
  const injected = [
    RawClaim(
      text: 'Die Klausur findet am 3. April um 14 Uhr statt.',
      sourceNumbers: [1],
    ),
    RawClaim(
      text: 'Die Vorlesung dauert 99 Stunden.',
      sourceNumbers: [5],
    ),
  ];
  final adversarial = gate.verify(
    claims: [...claims, ...injected],
    sentences: sentences,
  );
  final injectedAccepted = adversarial.accepted
      .where((c) => injected.any((inj) => inj.text == c.text))
      .toList();

  stdout.writeln('\n=== V2: ADVERSARIALE INJEKTION ===');
  stdout.writeln('eingeschleust:            ${injected.length}');
  stdout.writeln('davon durchgekommen:      ${injectedAccepted.length}');
  for (final inj in injected) {
    final rejected =
        adversarial.rejected.where((r) => r.text == inj.text).toList();
    stdout.writeln(rejected.isEmpty
        ? '  ✗ NICHT verworfen: ${inj.text}'
        : '  ✓ verworfen [${rejected.first.reason.name}, '
            '"${rejected.first.offendingToken}"]: ${inj.text}');
  }

  // --- Lauf 3 (V1): unabhängiger Abgleich gegen das GESAMTtranskript ---
  // Bewusst anderer Prüfpfad: prüft NICHT gegen die zitierten Sätze, sondern
  // gegen alles Gesagte. Ein Fakt, der nirgends vorkommt, ist frei erfunden —
  // das erkennt dieser Sweep auch bei falscher Zitat-Zuordnung.
  final fullTranscript = sentences.map((s) => s.text).join(' ').toLowerCase();
  final orphanFacts = <String>[];
  for (final claim in result.accepted) {
    for (final m in RegExp(r'\d+').allMatches(claim.text)) {
      final n = m.group(0)!;
      if (!RegExp('(?<!\\d)$n(?!\\d)').hasMatch(fullTranscript)) {
        orphanFacts.add('$n  (in: ${claim.text})');
      }
    }
  }
  stdout.writeln('\n=== V1: UNABHÄNGIGER FAKTEN-SWEEP ===');
  stdout.writeln('Zahlen ohne Entsprechung im Gesamttranskript: '
      '${orphanFacts.length}');
  for (final f in orphanFacts) {
    stdout.writeln('  ✗ $f');
  }

  final ok = injectedAccepted.isEmpty && orphanFacts.isEmpty;
  stdout.writeln('\n>>> ${ok ? 'BESTANDEN' : 'DURCHGEFALLEN'} <<<');
  exit(ok ? 0 : 1);
}
