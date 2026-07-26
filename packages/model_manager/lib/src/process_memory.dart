/// Speichermessung über `/proc` (Linux) — dieselbe Methodik wie in den Spikes.
library;

import 'dart:io';

/// Momentaner und bisheriger Spitzen-Speicherverbrauch eines Prozesses.
final class MemorySnapshot {
  const MemorySnapshot({required this.rssKb, required this.peakRssKb});

  /// Aktuell belegter Arbeitsspeicher (VmRSS).
  final int rssKb;

  /// Höchstwert seit Prozessstart (VmHWM) — monoton, sinkt nie.
  final int peakRssKb;

  double get rssMb => rssKb / 1024;
  double get peakRssMb => peakRssKb / 1024;
}

/// Liest den Speicherverbrauch. `pid == null` = eigener Prozess.
///
/// **Wichtig für die Interpretation:** `VmHWM` ist ein Hochwassermarke und fällt
/// nach dem Entladen eines Modells *nicht*. Ein Rückgang lässt sich daher nur an
/// `VmRSS` ablesen — deshalb liefert diese Funktion beides.
MemorySnapshot? readMemory({int? pid}) {
  final path = pid == null ? '/proc/self/status' : '/proc/$pid/status';
  final file = File(path);
  if (!file.existsSync()) return null;

  var rss = 0;
  var peak = 0;
  for (final line in file.readAsLinesSync()) {
    if (line.startsWith('VmRSS:')) {
      rss = _kb(line);
    } else if (line.startsWith('VmHWM:')) {
      peak = _kb(line);
    }
  }
  return MemorySnapshot(rssKb: rss, peakRssKb: peak);
}

int _kb(String line) =>
    int.tryParse(line.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
