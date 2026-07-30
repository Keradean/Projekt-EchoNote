/// Zeitangaben und die Kennzeichnung unsicherer Passagen (Kap. 11).
///
/// Beides steht hier und nicht in der Oberfläche, weil es **zwei** Ausgaben
/// gibt: die App und den Export. Zwei Fassungen desselben Formats wären genau
/// die Art von stiller Abweichung, die niemandem auffällt — bis im exportierten
/// Dokument eine unsichere Stelle anders (oder gar nicht) markiert ist als im
/// Programm.
library;

String formatTimestamp(int ms) {
  final d = Duration(milliseconds: ms);
  final h = d.inHours.toString().padLeft(2, '0');
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

/// Kennzeichnung einer unsicheren Passage im geforderten Format (Kap. 11).
String uncertainMarker(int startMs) =>
    '[Unklare Passage ${formatTimestamp(startMs)}]';
