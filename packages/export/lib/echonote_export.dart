/// EchoNote Export-Engine — M0-Stub. Echter MD/JSON-Export + sicheres Löschen
/// folgt in M7.
library;

import 'package:echonote_domain/echonote_domain.dart';

final class StubExporter implements Exporter {
  const StubExporter();

  @override
  Future<Result<String>> exportMarkdown(ProjectId project) async => Err(
        const AppError(
          code: ErrorCodes.ioError,
          userMessage: 'Export ist in M0 noch nicht verfügbar.',
        ),
      );

  @override
  Future<Result<String>> exportJson(ProjectId project) async => Err(
        const AppError(
          code: ErrorCodes.ioError,
          userMessage: 'Export ist in M0 noch nicht verfügbar.',
        ),
      );
}
