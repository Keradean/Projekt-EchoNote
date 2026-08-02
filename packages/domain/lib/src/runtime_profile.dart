/// Wie die nativen Runtimes ausgeführt werden (Kap. 09).
///
/// **Bewusst allgemein und nicht als GPU-Sonderfall.** Die Frage „welches
/// Binary passt zu dieser Maschine?" stellt sich mehrfach und wird sich weiter
/// stellen: CPU gegen CUDA unter Linux (jetzt), CPU-Windows gegen CUDA-Windows
/// (später, siehe `docs/architecture/WINDOWS-PORTABILITAET.md`, E1/E4), und bei
/// Bedarf Vulkan für Karten ohne NVIDIA. Wer das als „if GPU" schreibt, baut es
/// beim zweiten Mal noch einmal.
///
/// Das Profil ist ein **Wert**, kein Verhalten: Es sagt, *womit* gerechnet wird,
/// nicht *wie*. Die Runner übersetzen es in Argumente; die Erkennung, die es
/// erzeugt, liegt außerhalb (sie braucht I/O, das hier nicht hingehört).
library;

/// Rechenwerk, auf dem die Transkription läuft.
enum Accelerator {
  /// Ausdrücklich CPU — nicht „mangels Alternative", sondern erzwungen.
  ///
  /// Der Unterschied ist für Messungen entscheidend: Ein Binary ohne
  /// GPU-Backend rechnet zwangsläufig auf der CPU, ein Binary **mit**
  /// GPU-Backend nimmt die GPU von selbst. Nur ein erzwungenes `cpuOnly`
  /// macht eine FLOOR-Zusicherung nachprüfbar.
  cpuOnly,

  /// NVIDIA über CUDA.
  cuda,
}

final class RuntimeProfile {
  const RuntimeProfile({
    required this.whisperBinary,
    required this.accelerator,
    this.reason = '',
  });

  /// Das **ausgewählte** Whisper-Binary. Auf einer Maschine ohne CUDA-Laufzeit
  /// muss hier das CPU-Binary stehen — ein CUDA-Binary startete dort nicht
  /// einmal (gemessen, siehe `docs/architecture/GPU-TRANSKRIPTION.md`).
  final String whisperBinary;

  final Accelerator accelerator;

  /// Warum diese Wahl fiel — für Diagnose-Panel und Log. Reine Anzeige, nie
  /// Steuerung. Ohne diesen Satz ist eine überraschende Laufzeit nicht
  /// einzuordnen, und genau daran wurde in diesem Projekt schon Zeit verloren.
  final String reason;

  bool get usesGpu => accelerator != Accelerator.cpuOnly;

  /// Kurzform für die Oberfläche.
  String get label => switch (accelerator) {
        Accelerator.cpuOnly => 'CPU',
        Accelerator.cuda => 'GPU (CUDA)',
      };

  RuntimeProfile copyWith({
    String? whisperBinary,
    Accelerator? accelerator,
    String? reason,
  }) =>
      RuntimeProfile(
        whisperBinary: whisperBinary ?? this.whisperBinary,
        accelerator: accelerator ?? this.accelerator,
        reason: reason ?? this.reason,
      );
}
