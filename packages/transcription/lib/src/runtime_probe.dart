/// Wählt das Whisper-Binary, das zu dieser Maschine passt.
///
/// **Warum das die kritische Stelle ist, und nicht das Tempo:** Ein
/// CUDA-Binary ist gegen `libcudart`/`libcublas` gelinkt und startet auf einer
/// Maschine ohne CUDA-Laufzeit **gar nicht** — der Prozess scheitert am
/// dynamischen Linken, bevor eine Zeile Code läuft:
///
/// ```
/// error while loading shared libraries: libcudart.so.13:
///   cannot open shared object file: No such file or directory
/// ```
///
/// (Gemessen, siehe `docs/architecture/GPU-TRANSKRIPTION.md`, Abschnitt 3.3.)
/// Kein Fallback im Programm kann das abfangen, weil kein Programm zur
/// Ausführung kommt. Wählt die Erkennung hier falsch, bekommt genau der
/// FLOOR-Nutzer — der ohne NVIDIA, für den v1 gebaut ist — ein Programm, das
/// nichts transkribiert. Das ist der eine Punkt, an dem das FLOOR-Versprechen
/// bricht.
///
/// Deshalb ist die entscheidende Frage nicht „gibt es eine GPU?", sondern
/// **„startet dieses Binary hier überhaupt?"** — und die wird beantwortet,
/// indem es gestartet wird. Ob dann auch eine GPU gefunden wird, klärt
/// whisper.cpp selbst und fällt intern sauber auf CPU zurück (gemessen: gleiche
/// Ausgabe, nur langsamer).
library;

import 'dart:io';

import 'package:echonote_domain/echonote_domain.dart';

/// Prüft, ob ein Binary auf dieser Maschine startfähig ist.
///
/// Injizierbar, damit Tests eine Maschine **ohne** CUDA nachstellen können —
/// ohne das wäre die wichtigste Zusage dieser Klasse auf der Entwicklermaschine
/// mit 4080 gar nicht prüfbar.
typedef BinaryStartCheck = bool Function(String binaryPath);

/// Startet das Binary mit `--help`: Es druckt und beendet sich, lädt aber
/// vorher den vollständigen Bibliothekssatz. Genau das ist die Prüfung.
bool defaultStartCheck(String binaryPath) {
  try {
    final r = Process.runSync(binaryPath, ['--help']);
    return r.exitCode == 0;
  } catch (_) {
    // Nicht ausführbar, nicht vorhanden, Linker-Fehler — alles dasselbe
    // Ergebnis: Dieses Binary ist hier nicht benutzbar.
    return false;
  }
}

final class WhisperRuntimeProbe {
  const WhisperRuntimeProbe({
    required this.cpuBinary,
    this.cudaBinary,
    this.forceCpu = false,
    this.startCheck = defaultStartCheck,
  });

  /// Das Binary ohne GPU-Backend. **Immer** vorhanden und immer der Rückfall.
  final String cpuBinary;

  /// Das CUDA-Binary, falls mitgeliefert. `null` heißt schlicht: gibt es hier
  /// nicht (etwa in einer CPU-only-Auslieferung).
  final String? cudaBinary;

  /// Erzwingt CPU, auch wenn eine GPU da wäre.
  ///
  /// Der Testschalter für FLOOR-Messungen: Ohne ihn nimmt ein CUDA-Binary die
  /// GPU von selbst, und jede „läuft auch auf schwacher Hardware"-Messung auf
  /// dieser Maschine wäre wertlos.
  final bool forceCpu;

  final BinaryStartCheck startCheck;

  RuntimeProfile choose() {
    if (forceCpu) {
      return RuntimeProfile(
        whisperBinary: cpuBinary,
        accelerator: Accelerator.cpuOnly,
        reason: 'CPU erzwungen (Messmodus)',
      );
    }

    final cuda = cudaBinary;
    if (cuda == null || cuda.isEmpty) {
      return RuntimeProfile(
        whisperBinary: cpuBinary,
        accelerator: Accelerator.cpuOnly,
        reason: 'kein CUDA-Binary mitgeliefert',
      );
    }
    if (!File(cuda).existsSync()) {
      return RuntimeProfile(
        whisperBinary: cpuBinary,
        accelerator: Accelerator.cpuOnly,
        reason: 'CUDA-Binary nicht gefunden',
      );
    }
    if (!startCheck(cuda)) {
      // Der FLOOR-Fall: Binary da, CUDA-Laufzeit nicht.
      return RuntimeProfile(
        whisperBinary: cpuBinary,
        accelerator: Accelerator.cpuOnly,
        reason: 'CUDA-Laufzeit fehlt — CUDA-Binary startet hier nicht',
      );
    }

    return RuntimeProfile(
      whisperBinary: cuda,
      accelerator: Accelerator.cuda,
      reason: 'CUDA-Binary startfähig',
    );
  }
}
