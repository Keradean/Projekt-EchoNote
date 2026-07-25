/// EchoNote Model-Manager — M0-Stub mit funktionierendem sequenziellem
/// Lade-Zustand (In-Memory). Echtes Laden/Entladen nativer Modelle folgt in M3.
///
/// Kernregel (Kap. 09, Spike A/B): nie zwei große Modelle gleichzeitig aktiv.
library;

import 'package:echonote_domain/echonote_domain.dart';

final class SequentialModelManager implements ModelManager {
  SequentialModelManager();

  ModelKind? _active;

  @override
  ModelKind? get active => _active;

  @override
  Future<Result<void>> load(ModelKind kind) async {
    // Sequenziell: ein zuvor aktives Modell wird implizit entladen.
    _active = kind;
    return const Ok(null);
  }

  @override
  Future<Result<void>> unload(ModelKind kind) async {
    if (_active == kind) _active = null;
    return const Ok(null);
  }
}
