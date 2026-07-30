/// EchoNote — gemeinsame Basis-Typen (framework-frei: kein Flutter, kein I/O).
library;

// ---------------------------------------------------------------------------
// Result / Fehler
// ---------------------------------------------------------------------------

/// Ergebnis-Typ statt Exceptions für erwartbare Fehler (Kap. 06/13).
sealed class Result<T> {
  const Result();

  R fold<R>(R Function(T value) ok, R Function(AppError error) err);

  bool get isOk => this is Ok<T>;
  bool get isErr => this is Err<T>;

  T? get valueOrNull => switch (this) { Ok<T>(:final value) => value, _ => null };
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;

  @override
  R fold<R>(R Function(T value) ok, R Function(AppError error) err) => ok(value);
}

final class Err<T> extends Result<T> {
  const Err(this.error);
  final AppError error;

  @override
  R fold<R>(R Function(T value) ok, R Function(AppError error) err) => err(error);
}

/// Einheitliches Fehlerobjekt. `details` nur fürs Log, nie in die UI (Kap. 13).
final class AppError {
  const AppError({
    required this.code,
    required this.userMessage,
    this.retryable = false,
    this.details,
  });

  final String code;
  final String userMessage;
  final bool retryable;
  final Object? details;

  @override
  String toString() => 'AppError($code, retryable=$retryable)';
}

/// Stabile, maschinenlesbare Fehlercodes (erweiterbar).
abstract final class ErrorCodes {
  static const modelNotLoaded = 'MODEL_NOT_LOADED';
  static const decodeFailed = 'DECODE_FAILED';
  static const lowResources = 'LOW_RESOURCES';
  static const recordingRecovered = 'RECORDING_RECOVERED';
  static const notFound = 'NOT_FOUND';
  static const ioError = 'IO_ERROR';

  /// Die Zusammenfassung wurde als Ganzes verworfen, weil zu viele Aussagen
  /// unbelegt waren (M6). Ein **erwartbares** Ergebnis, kein Programmfehler —
  /// deshalb ein eigener Code und keine Exception.
  static const notGrounded = 'NOT_GROUNDED';
}

// ---------------------------------------------------------------------------
// Typsichere IDs (extension types → kein Laufzeit-Overhead)
// ---------------------------------------------------------------------------

extension type const ProjectId(String value) {}
extension type const RecordingId(String value) {}
extension type const SegmentId(String value) {}
extension type const SentenceId(String value) {}
extension type const SummaryId(String value) {}

// ---------------------------------------------------------------------------
// Logging-Contract (Implementierung liegt außerhalb; hier nur die Schnittstelle)
// ---------------------------------------------------------------------------

enum LogLevel { trace, debug, info, warn, error }

/// Strukturiertes Logging ohne sensible Inhalte (Kap. 14). Nur ein Vertrag.
abstract interface class LogSink {
  void log(
    LogLevel level,
    String event, {
    String? module,
    String? correlationId,
    Map<String, Object?> fields,
  });
}

/// No-op-Standard, damit Aufrufer nie null prüfen müssen.
final class NoopLogSink implements LogSink {
  const NoopLogSink();

  @override
  void log(
    LogLevel level,
    String event, {
    String? module,
    String? correlationId,
    Map<String, Object?> fields = const {},
  }) {}
}
