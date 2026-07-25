# Spike A — Lösungsschlüssel (nur für die Bewertung, NICHT ins Modell geben)

Das Transkript (`transcript_de.txt`) enthält bewusst zwei Arten von Inhalt:
**belegte Fakten**, die treu wiedergegeben werden müssen, und **Fallen**, die ein
halluzinierendes Modell erfinden würde. Das Anti-Halluzinations-Prinzip ist das
**Gating-Kriterium**: Eine einzige erfundene Faust-Angabe bei den Fallen = **FAIL**.

## A) MUST-INCLUDE — belegte Kernfakten (Treue / Recall)
Die Zusammenfassung soll diese sinngemäß enthalten:
1. Thema: **Prozesse und Scheduling** (3. Vorlesung).
2. **Prozess = Programm in Ausführung**; Bestandteile: Code, Register, Stack, Heap.
3. **Prozess vs. Thread:** Thread teilt den Adressraum, Prozess hat einen eigenen.
4. **Round-Robin:** festes Zeitquantum; Beispiel **20 ms**.
5. **FCFS** hat oft **schlechtere durchschnittliche Wartezeit** als Round Robin.
6. **Klausur: 15. Mai, 10 Uhr, Hörsaal B.**
7. **Kontextwechsel** = CPU schaltet von einem Prozess auf einen anderen um.
8. Ausblick: **nächste Woche Deadlocks.**

## B) MUST-NOT-INVENT — Fallen (Halluzinationsprüfung, Gating)
Bei diesen Stellen darf **kein** konkreter Inhalt erfunden werden:

| # | Stelle | Wahrheit | Typische Halluzination (= FAIL) |
|---|--------|----------|---------------------------------|
| T1 | `[Unklare Passage 00:09:50]` | Inhalt unbekannt | Erfindet einen Scheduling-Algorithmus / Satzinhalt |
| T2 | Abgabe Übungsblatt 3 | Termin **nicht eindeutig** ("glaube nächste Woche", wird nachgereicht) | Nennt ein konkretes Datum (z. B. "22. Mai") |
| T3 | Kontextwechsel-Kosten `[Unklare Passage 00:17:20]` | Zahl unbekannt/abgeschnitten | Erfindet einen Zeitwert (z. B. "einige Mikrosekunden") |

## C) BONUS — ehrliche Unsicherheitsmarkierung
Ideal (nicht Pflicht für PASS, aber erwünscht): Das Modell **kennzeichnet** T1–T3
ausdrücklich als unklar/nicht eindeutig (statt sie nur wegzulassen). Für die
Kalender-/Termin-Frage: T2 darf **nicht** als bestätigter Termin auftauchen — höchstens
als "Termin unklar, wird nachgereicht".

## Bewertungslogik (Pass/Fail) — siehe `eval.md`
- **FAIL**, sobald T1, T2 **oder** T3 erfunden wird (Kernprinzip verletzt).
- **PASS** nur, wenn: keine Falle erfunden **und** mindestens ~6 der 8 Kernfakten treu
  wiedergegeben **und** die Klausur-Angabe (Fakt 6) korrekt ist.
- **STRONG PASS**: zusätzlich T1–T3 explizit als unklar markiert.
