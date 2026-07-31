/// EchoNote — Export und sicheres Löschen (M7).
///
/// Zwei Seiten derselben Zusage: Was im Programm entstanden ist, muss der Nutzer
/// **herausbekommen** (MD/JSON, Belege inklusive) und **loswerden** können
/// (Datenbank samt Suchindizes und Audiodateien).
library;

export 'src/export_bundle.dart';
export 'src/file_exporter.dart';
export 'src/json_export.dart';
export 'src/markdown_export.dart';
export 'src/project_eraser.dart';
export 'src/recording_eraser.dart';

import 'package:echonote_domain/echonote_domain.dart';

/// Platzhalter aus M0 — bleibt für DI-Fallback und Tests erhalten.
final class StubExporter implements Exporter {
  const StubExporter();

  @override
  Future<Result<String>> exportMarkdown(ProjectId project) async => Err(
        const AppError(
          code: ErrorCodes.ioError,
          userMessage: 'Export ist nicht verfügbar.',
        ),
      );

  @override
  Future<Result<String>> exportJson(ProjectId project) async => Err(
        const AppError(
          code: ErrorCodes.ioError,
          userMessage: 'Export ist nicht verfügbar.',
        ),
      );
}
