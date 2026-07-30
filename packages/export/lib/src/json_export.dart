/// JSON-Fassung eines Projekts (M7) — **mit** Gegenrichtung.
///
/// Der Leseweg [bundleFromJson] existiert, damit „verlustfrei" prüfbar ist statt
/// behauptet: Ein Test schreibt, liest zurück und vergleicht. Ohne diese
/// Richtung könnte der Export stillschweigend ein Feld weglassen — am
/// wahrscheinlichsten genau die unbequemen (Unsicherheit, Verwerfungen,
/// Fehlstellen) — und niemandem fiele es auf.
library;

import 'dart:convert';

import 'package:echonote_domain/echonote_domain.dart';

import 'export_bundle.dart';

/// Formatkennung im Dokument: Wer die Datei in einem Jahr wiederfindet, soll
/// erkennen, was sie ist und nach welcher Fassung sie gelesen werden will.
const exportFormat = 'echonote-project-export';
const exportFormatVersion = 1;

String renderJson(ExportBundle b) =>
    const JsonEncoder.withIndent('  ').convert(bundleToMap(b));

Map<String, dynamic> bundleToMap(ExportBundle b) => {
      'format': exportFormat,
      'version': exportFormatVersion,
      'exportedAt': b.exportedAt.toIso8601String(),
      // Der Vorbehalt gehört auch in die Maschinenfassung: Wer sie
      // weiterverarbeitet, übernimmt sonst die Aussagen ohne ihn.
      'disclosure': b.disclosure,
      'project': {
        'id': b.project.id.value,
        'name': b.project.name,
        'createdAt': b.project.createdAt.toIso8601String(),
        'defaultLanguage': b.project.defaultLanguage,
      },
      'recordings': [
        for (final r in b.recordings)
          {
            'id': r.recording.id.value,
            'title': r.recording.title,
            'startedAt': r.recording.startedAt.toIso8601String(),
            'segments': [
              for (final s in r.segments)
                {
                  'id': s.id.value,
                  'index': s.index,
                  'filePath': s.filePath,
                  'startMs': s.startMs,
                  'endMs': s.endMs,
                },
            ],
            'sentences': [for (final s in r.sentences) _sentenceToMap(s)],
            'summary': r.summary == null ? null : _summaryToMap(r.summary!),
          },
      ],
    };

Map<String, dynamic> _sentenceToMap(TranscriptSentence s) => {
      'id': s.id.value,
      'segmentId': s.segmentId.value,
      'text': s.text,
      'startMs': s.startMs,
      'endMs': s.endMs,
      'confidence': s.confidence,
      'isUncertain': s.isUncertain,
      'uncertaintyMarker': s.isUncertain ? uncertainMarker(s.startMs) : null,
      'audioRef': {
        'segmentId': s.audioRef.segmentId.value,
        'offsetMs': s.audioRef.offsetMs,
      },
      'model': s.model,
      'editedByUser': s.editedByUser,
    };

Map<String, dynamic> _summaryToMap(Summary s) => {
      'id': s.id.value,
      'createdAt': s.createdAt.toIso8601String(),
      'level': s.level,
      'model': s.model,
      // Ausdrücklich als Feld, nicht nur implizit über eine nicht-leere
      // Lückenliste: Ein Leser, der nur dieses Flag prüft, darf nicht getäuscht
      // werden.
      'isIncomplete': s.isIncomplete,
      'claims': [
        for (final c in s.result.accepted)
          {
            'text': c.text,
            'isUncertain': c.isUncertain,
            'sources': [
              for (final src in c.sources)
                {
                  'sentenceId': src.id.value,
                  'startMs': src.startMs,
                  'timestamp': formatTimestamp(src.startMs),
                  'text': src.text,
                  'audioRef': {
                    'segmentId': src.audioRef.segmentId.value,
                    'offsetMs': src.audioRef.offsetMs,
                  },
                },
            ],
          },
      ],
      'rejected': [
        for (final r in s.result.rejected)
          {
            'text': r.text,
            'reason': r.reason.name,
            'offendingToken': r.offendingToken,
          },
      ],
      'gaps': [
        for (final g in s.gaps)
          {
            'firstSentenceNumber': g.firstSentenceNumber,
            'lastSentenceNumber': g.lastSentenceNumber,
            'reason': g.reason,
          },
      ],
    };

/// Liest eine exportierte Datei zurück in Domänenobjekte.
///
/// Kein Import in die Datenbank (das wäre ein eigenes Thema mit Konflikt- und
/// Dublettenfragen), sondern der Nachweis, dass **im Dokument alles steht**, was
/// die App kennt.
ExportBundle bundleFromJson(String json) {
  final map = jsonDecode(json) as Map<String, dynamic>;
  if (map['format'] != exportFormat) {
    throw FormatException('Fremdes Format: ${map['format']}');
  }
  final p = map['project'] as Map<String, dynamic>;

  return ExportBundle(
    exportedAt: DateTime.parse(map['exportedAt'] as String),
    project: Project(
      id: ProjectId(p['id'] as String),
      name: p['name'] as String,
      createdAt: DateTime.parse(p['createdAt'] as String),
      // Der Speicherort ist gerätespezifisch und steht bewusst nicht in der
      // Datei — er sagt über den Inhalt nichts und über den Rechner zu viel.
      storagePath: '',
      defaultLanguage: p['defaultLanguage'] as String,
    ),
    recordings: [
      for (final r in (map['recordings'] as List).cast<Map<String, dynamic>>())
        _recordingFromMap(r, ProjectId(p['id'] as String)),
    ],
  );
}

RecordingExport _recordingFromMap(Map<String, dynamic> r, ProjectId project) {
  final recordingId = RecordingId(r['id'] as String);
  final sentences = [
    for (final s in (r['sentences'] as List).cast<Map<String, dynamic>>())
      _sentenceFromMap(s, recordingId),
  ];
  return RecordingExport(
    recording: Recording(
      id: recordingId,
      projectId: project,
      title: r['title'] as String,
      startedAt: DateTime.parse(r['startedAt'] as String),
    ),
    segments: [
      for (final s in (r['segments'] as List).cast<Map<String, dynamic>>())
        Segment(
          id: SegmentId(s['id'] as String),
          recordingId: recordingId,
          index: s['index'] as int,
          filePath: s['filePath'] as String,
          startMs: s['startMs'] as int,
          endMs: s['endMs'] as int,
        ),
    ],
    sentences: sentences,
    summary: r['summary'] == null
        ? null
        : _summaryFromMap(
            r['summary'] as Map<String, dynamic>,
            recordingId,
            {for (final s in sentences) s.id.value: s},
          ),
  );
}

TranscriptSentence _sentenceFromMap(
  Map<String, dynamic> s,
  RecordingId recording,
) {
  final ref = s['audioRef'] as Map<String, dynamic>;
  return TranscriptSentence(
    id: SentenceId(s['id'] as String),
    recordingId: recording,
    segmentId: SegmentId(s['segmentId'] as String),
    text: s['text'] as String,
    startMs: s['startMs'] as int,
    endMs: s['endMs'] as int,
    confidence: (s['confidence'] as num).toDouble(),
    audioRef: AudioRef(
      segmentId: SegmentId(ref['segmentId'] as String),
      offsetMs: ref['offsetMs'] as int,
    ),
    isUncertain: s['isUncertain'] as bool,
    model: s['model'] as String,
    editedByUser: s['editedByUser'] as bool,
  );
}

Summary _summaryFromMap(
  Map<String, dynamic> s,
  RecordingId recording,
  Map<String, TranscriptSentence> byId,
) =>
    Summary(
      id: SummaryId(s['id'] as String),
      recordingId: recording,
      createdAt: DateTime.parse(s['createdAt'] as String),
      level: s['level'] as String,
      model: s['model'] as String,
      result: GroundingResult(
        accepted: [
          for (final c in (s['claims'] as List).cast<Map<String, dynamic>>())
            GroundedClaim(
              text: c['text'] as String,
              isUncertain: c['isUncertain'] as bool,
              // Die Quellen werden über die Satz-IDs wieder an die echten Sätze
              // gebunden — genau die Belegkette, die der Export tragen soll.
              sources: [
                for (final src in (c['sources'] as List).cast<Map<String, dynamic>>())
                  byId[src['sentenceId'] as String] ??
                      (throw FormatException(
                          'Beleg ohne Satz: ${src['sentenceId']}')),
              ],
            ),
        ],
        rejected: [
          for (final r in (s['rejected'] as List).cast<Map<String, dynamic>>())
            RejectedClaim(
              text: r['text'] as String,
              reason: RejectionReason.values
                  .firstWhere((v) => v.name == r['reason']),
              offendingToken: r['offendingToken'] as String?,
            ),
        ],
        summaryRejected: false,
      ),
      gaps: [
        for (final g in (s['gaps'] as List).cast<Map<String, dynamic>>())
          UnprocessedSection(
            firstSentenceNumber: g['firstSentenceNumber'] as int,
            lastSentenceNumber: g['lastSentenceNumber'] as int,
            reason: g['reason'] as String,
          ),
      ],
    );
