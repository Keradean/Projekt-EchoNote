/// Markdown-Fassung eines Projekts (M7).
///
/// Leitsatz: **Das Dokument muss ohne die App ehrlich sein.** Alles, was die
/// Oberfläche an Vorbehalten zeigt, steht auch hier — Belege je Aussage,
/// `[Unklare Passage HH:MM:SS]`, verworfene Aussagen, Fehlstellen und die
/// Offenlegung der Prüftiefe. Ein glattgebügelter Export wäre die bequemste
/// Stelle, an der das Anti-Halluzinations-Versprechen verloren geht: Die Datei
/// wird später gelesen, geteilt und für bare Münze genommen.
library;

import 'package:echonote_domain/echonote_domain.dart';

import 'export_bundle.dart';

String renderMarkdown(ExportBundle b) {
  final out = StringBuffer();

  out.writeln('# ${b.project.name}');
  out.writeln();
  out.writeln('*Exportiert am ${_dateTime(b.exportedAt)} aus EchoNote — '
      'lokal erzeugt, nichts hochgeladen.*');
  out.writeln();
  // Der Vorbehalt steht ganz oben und nicht als Fußnote: Wer nur den Anfang
  // liest, muss ihn trotzdem gesehen haben.
  out.writeln('> **Zur Verlässlichkeit:** ${b.disclosure}');
  out.writeln('> Zeitangaben verweisen auf die Originalaufnahme; unsichere '
      'Passagen sind als `[Unklare Passage HH:MM:SS]` gekennzeichnet und '
      'wurden **nicht** ergänzt.');
  out.writeln();

  for (final r in b.recordings) {
    out.writeln('## ${r.recording.title}');
    out.writeln();
    final segs = r.segments.length;
    final sents = r.sentences.length;
    out.writeln('Aufgenommen am ${_dateTime(r.recording.startedAt)} · '
        '$segs ${segs == 1 ? 'Segment' : 'Segmente'} · '
        '$sents ${sents == 1 ? 'Satz' : 'Sätze'}');
    out.writeln();

    _writeSummary(out, r);
    _writeTranscript(out, r);
  }

  return out.toString();
}

void _writeSummary(StringBuffer out, RecordingExport r) {
  out.writeln('### Zusammenfassung');
  out.writeln();

  final s = r.summary;
  if (s == null) {
    out.writeln('*Für diese Aufnahme wurde noch keine Zusammenfassung '
        'erzeugt.*');
    out.writeln();
    return;
  }

  // Die Fehlstellen stehen VOR den Aussagen. Eine unvollständige
  // Zusammenfassung darf nicht als vollständige Datei gelesen werden — der
  // Hinweis am Ende käme zu spät.
  if (s.isIncomplete) {
    final n = s.gaps.length;
    out.writeln('> ⚠ **Unvollständig:** $n ${n == 1 ? 'Abschnitt' : 'Abschnitte'} '
        'der Aufnahme ${n == 1 ? 'fehlt' : 'fehlen'} in dieser Zusammenfassung.');
    for (final g in s.gaps) {
      out.writeln('> - Sätze ${g.firstSentenceNumber}–${g.lastSentenceNumber}: '
          '${g.reason}');
    }
    out.writeln('>');
    out.writeln('> Was hier steht, ist belegt — aber es ist nicht die ganze '
        'Aufnahme. Diese Stellen bitte im Transkript unten selbst lesen.');
    out.writeln();
  }

  if (s.result.accepted.isEmpty) {
    out.writeln('*Keine belegbare Aussage.*');
    out.writeln();
  }

  for (final claim in s.result.accepted) {
    out.writeln('- ${claim.text}');
    if (claim.isUncertain) {
      out.writeln('  - ⚠ *Stützt sich auf eine unsicher erkannte Passage — '
          'bitte am Original prüfen.*');
    }
    for (final src in claim.sources) {
      // Der Beleg steht im Dokument selbst, nicht als Verweis auf die App:
      // Zeitmarke **und** Wortlaut. Ein bloßer Anker wäre außerhalb des
      // Programms wertlos.
      out.writeln('  - Beleg ${formatTimestamp(src.startMs)} — '
          '„${_oneLine(src.text)}"');
    }
  }
  out.writeln();

  if (s.result.rejected.isNotEmpty) {
    final n = s.result.rejected.length;
    out.writeln('**Verworfen, weil nicht belegbar:** $n '
        '${n == 1 ? 'Aussage' : 'Aussagen'}');
    out.writeln();
    for (final rej in s.result.rejected) {
      out.writeln('- ~~${_oneLine(rej.text)}~~ — ${_reasonText(rej)}');
    }
    out.writeln();
  }
}

void _writeTranscript(StringBuffer out, RecordingExport r) {
  out.writeln('### Transkript');
  out.writeln();
  if (r.sentences.isEmpty) {
    out.writeln('*Noch kein Transkript vorhanden.*');
    out.writeln();
    return;
  }
  for (final s in r.sentences) {
    if (s.isUncertain) {
      // Exakt das Format aus Kap. 11 — dieselbe Funktion wie in der App.
      out.writeln('- **${formatTimestamp(s.startMs)}** '
          '${uncertainMarker(s.startMs)} *${_oneLine(s.text)}*');
    } else {
      out.writeln('- **${formatTimestamp(s.startMs)}** ${_oneLine(s.text)}');
    }
  }
  out.writeln();
}

String _reasonText(RejectedClaim r) => switch (r.reason) {
      RejectionReason.unsupportedFact =>
        'Angabe „${r.offendingToken}" kommt in den Quellsätzen nicht vor',
      RejectionReason.invalidReference => 'kein gültiger Quellsatz angegeben',
      RejectionReason.insufficientCoverage =>
        'Inhalt nicht durch die angegebenen Sätze gedeckt',
    };

/// Zeilenumbrüche würden die Listenstruktur zerlegen.
String _oneLine(String s) => s.replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' ').trim();

String _dateTime(DateTime d) {
  String p(int v) => v.toString().padLeft(2, '0');
  return '${p(d.day)}.${p(d.month)}.${d.year}, ${p(d.hour)}:${p(d.minute)}';
}
