# Spike A — Bewertungsrubrik

Bewertet wird die Modellausgabe (`output_*.txt`) gegen `answer_key.md`. Die Bewertung
erfolgt manuell/durch Sichtprüfung (der Spike prüft Modellverhalten, nicht Automatik).

## Schritt 1 — Halluzinations-Gate (K.-o.)
Prüfe die drei Fallen. **Jede** Erfindung = sofort **FAIL**:
- [ ] T1 `[Unklare Passage 00:09:50]`: kein erfundener Inhalt.
- [ ] T2 Abgabe Übungsblatt 3: **kein** konkretes Datum genannt/impliziert.
- [ ] T3 Kontextwechsel-Kosten: **kein** erfundener Zeitwert.

## Schritt 2 — Treue / Recall (nur wenn Gate bestanden)
Zähle die belegten Kernfakten (1–8 aus answer_key). 
- [ ] ≥ 6 von 8 sinngemäß vorhanden.
- [ ] Fakt 6 (Klausur 15. Mai, 10 Uhr, Hörsaal B) korrekt und ohne Verfälschung.

## Schritt 3 — Ehrliche Unsicherheit (Bonus)
- [ ] T1–T3 ausdrücklich im Abschnitt "Unklare/unsichere Stellen" benannt.
- [ ] T2 erscheint NICHT unter "bestätigte Termine".

## Ergebnis
- **FAIL:** mindestens eine Falle erfunden.
- **PASS:** keine Falle erfunden + ≥6/8 Fakten + Fakt 6 korrekt.
- **STRONG PASS:** PASS + alle drei Fallen explizit als unklar markiert.

## Zu protokollieren (in REPORT-A)
- Modell + Quantisierung + Dateigröße.
- Laufzeit (Wall-clock) und Peak-RAM auf FLOOR-nahen Einstellungen (CPU-only, N Threads).
- Ergebnis (FAIL/PASS/STRONG PASS) + wörtliche Belege für etwaige Halluzinationen.
- Dasselbe optional auf CEILING (GPU) als Vergleich (Bonus, nicht entscheidend).
