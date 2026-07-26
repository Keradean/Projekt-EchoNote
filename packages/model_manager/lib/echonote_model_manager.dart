/// EchoNote Model-Manager (M3): erzwingt **sequenzielles** Modell-Laden.
///
/// Grund (Spike A/B, Kap. 09): Auf dem FLOOR (16 GB RAM) sind 7B-LLM (~7,9 GB) und
/// Whisper (~2 GB) zusammen mit OS und App nicht sicher koresident. Der Manager ist
/// daher kein Komfort-Feature, sondern die **OOM-Absicherung**: Ein Load ist nur
/// erlaubt, wenn kein anderes großes Modell aktiv ist.
library;

export 'src/process_memory.dart';

import 'dart:async';

import 'package:echonote_domain/echonote_domain.dart';

import 'src/process_memory.dart';

/// Lädt/entlädt ein konkretes Modell. Implementierungen halten die Ressource
/// (Prozess, FFI-Handle) und geben sie beim Entladen nachweislich frei.
abstract interface class ModelSlot {
  ModelKind get kind;
  Future<void> load();
  Future<void> unload();
  bool get isLoaded;
}

/// Setzt durch, dass immer höchstens **ein** großes Modell geladen ist.
final class SequentialModelManager implements ModelManager {
  SequentialModelManager({Map<ModelKind, ModelSlot>? slots})
      : _slots = slots ?? const {};

  final Map<ModelKind, ModelSlot> _slots;
  ModelKind? _active;

  // Serialisiert Load/Unload — parallele Aufrufe dürfen die Invariante
  // "höchstens ein Modell" nicht unterlaufen.
  Future<void> _lock = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final done = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        done.complete(await action());
      } catch (e, st) {
        done.completeError(e, st);
      }
    });
    return done.future;
  }

  @override
  ModelKind? get active => _active;

  /// Speicherbild des aktuellen Prozesses (für Messung/Diagnose).
  MemorySnapshot? get memory => readMemory();

  @override
  Future<Result<void>> load(ModelKind kind) => _serialized(() async {
        if (_active == kind) return const Ok(null);

        // Kernregel: vor jedem Load wird ein anderes aktives Modell entladen.
        if (_active != null) {
          final freed = await _unloadUnlocked(_active!);
          if (freed.isErr) return freed;
        }

        try {
          await _slots[kind]?.load();
          _active = kind;
          return const Ok(null);
        } catch (e) {
          return Err(AppError(
            code: ErrorCodes.modelNotLoaded,
            userMessage: 'Modell konnte nicht geladen werden.',
            retryable: true,
            details: e,
          ));
        }
      });

  @override
  Future<Result<void>> unload(ModelKind kind) =>
      _serialized(() => _unloadUnlocked(kind));

  Future<Result<void>> _unloadUnlocked(ModelKind kind) async {
    try {
      await _slots[kind]?.unload();
      if (_active == kind) _active = null;
      return const Ok(null);
    } catch (e) {
      return Err(AppError(
        code: ErrorCodes.lowResources,
        userMessage: 'Modell konnte nicht entladen werden.',
        details: e,
      ));
    }
  }

  /// Führt [action] mit geladenem [kind] aus und entlädt danach zuverlässig.
  ///
  /// Das ist der vorgesehene Weg für den v1-Ablauf
  /// (Whisper → transkribieren → entladen → LLM → zusammenfassen).
  Future<Result<T>> withModel<T>(
    ModelKind kind,
    Future<T> Function() action,
  ) async {
    final loaded = await load(kind);
    if (loaded.isErr) {
      return Err(loaded.fold((_) => throw StateError('unreachable'), (e) => e));
    }
    try {
      return Ok(await action());
    } finally {
      await unload(kind);
    }
  }
}
