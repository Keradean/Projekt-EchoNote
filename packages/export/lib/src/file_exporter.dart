/// Export als Datei (M7).
library;

import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';

import 'export_bundle.dart';
import 'json_export.dart';
import 'markdown_export.dart';

/// Sammelt ein Projekt aus den Repositories und schreibt es als Datei.
///
/// Der Sammelweg ist für beide Formate derselbe (siehe [ExportBundle]); hier
/// kommt nur das Schreiben dazu.
final class FileExporter implements Exporter {
  FileExporter({
    required this.projects,
    required this.recordings,
    required this.segments,
    required this.transcripts,
    required this.summaries,
    required this.outputDir,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ProjectRepository projects;
  final RecordingRepository recordings;
  final SegmentRepository segments;
  final TranscriptRepository transcripts;
  final SummaryRepository summaries;

  /// Zielordner. Bewusst von außen gesetzt statt aus `project.storagePath`
  /// abgeleitet: In v1 teilen sich alle Projekte einen Speicherort, und ein
  /// Export gehört an eine vorhersagbare Stelle.
  final String outputDir;

  final DateTime Function() _now;

  @override
  Future<Result<String>> exportMarkdown(ProjectId project) =>
      _write(project, 'md', renderMarkdown);

  @override
  Future<Result<String>> exportJson(ProjectId project) =>
      _write(project, 'json', renderJson);

  Future<Result<String>> _write(
    ProjectId project,
    String extension,
    String Function(ExportBundle) render,
  ) async {
    final collected = await collect(project);
    if (collected case Err(:final error)) return Err(error);
    final bundle = collected.valueOrNull!;

    try {
      await Directory(outputDir).create(recursive: true);
      final path = '$outputDir/${_fileName(bundle, extension)}';
      await File(path).writeAsString(render(bundle), flush: true);
      return Ok(path);
    } catch (e) {
      return Err(AppError(
        code: ErrorCodes.ioError,
        userMessage: 'Der Export konnte nicht geschrieben werden.',
        details: '$e',
      ));
    }
  }

  /// Liest alles zusammen, was zum Projekt gehört — public, damit Tests das
  /// tatsächliche Abbild prüfen können und nicht eine Nachbildung davon.
  Future<Result<ExportBundle>> collect(ProjectId id) async {
    final project = await projects.byId(id);
    if (project case Err(:final error)) return Err(error);
    final p = project.valueOrNull;
    if (p == null) {
      return const Err(AppError(
        code: ErrorCodes.notFound,
        userMessage: 'Dieses Projekt gibt es nicht (mehr).',
      ));
    }

    final byProject = await recordings.byProject(id);
    if (byProject case Err(:final error)) return Err(error);

    final exports = <RecordingExport>[];
    for (final r in byProject.valueOrNull!) {
      final segs = await segments.byRecording(r.id);
      if (segs case Err(:final error)) return Err(error);
      final sentences = await transcripts.byRecording(r.id);
      if (sentences case Err(:final error)) return Err(error);
      final summary = await summaries.byRecording(r.id);
      if (summary case Err(:final error)) return Err(error);

      exports.add(RecordingExport(
        recording: r,
        segments: segs.valueOrNull!,
        sentences: sentences.valueOrNull!,
        summary: summary.valueOrNull,
      ));
    }

    return Ok(ExportBundle(
      project: p,
      recordings: exports,
      exportedAt: _now(),
    ));
  }

  String _fileName(ExportBundle b, String extension) {
    final d = b.exportedAt;
    String p(int v) => v.toString().padLeft(2, '0');
    final stamp = '${d.year}${p(d.month)}${p(d.day)}-${p(d.hour)}${p(d.minute)}';
    return '${_slug(b.project.name)}_$stamp.$extension';
  }

  /// Dateinamen ohne Überraschungen: Umlaute ausgeschrieben, alles andere
  /// Nicht-Alphanumerische zu `-`. Ein Projektname wie „Vorlesung 3/4" darf
  /// keinen Unterordner erzeugen.
  String _slug(String name) {
    const umlauts = {
      'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'ß': 'ss',
      'Ä': 'Ae', 'Ö': 'Oe', 'Ü': 'Ue',
    };
    var s = name;
    umlauts.forEach((from, to) => s = s.replaceAll(from, to));
    s = s.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
    return s.isEmpty ? 'projekt' : s;
  }
}
