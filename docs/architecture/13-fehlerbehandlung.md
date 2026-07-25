# 13 — Fehlerbehandlung (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## Grundhaltung
**Zuverlässigkeit** ist zweithöchste Priorität. Keine Aktion darf Daten verlieren; die
Aufnahme ist der am stärksten geschützte Pfad. Fehler werden erkannt, isoliert, geloggt
(Kap. 14) und — wo möglich — automatisch behoben, sonst klar kommuniziert.

## 1) Aufnahme (kritischster Pfad)
- **Kontinuierliches Schreiben:** Segmente werden fortlaufend `fsync`t und finalisiert;
  fertige Segmente sind unveränderlich.
- **PCM-Ringpuffer** für das offene Segment → nach Absturz daraus rekonstruierbar.
- **Crash-Recovery beim Start:** unterbrochene Aufnahme (`status=recording` ohne sauberes
  Ende) erkennen → letztes Segment reparieren/abschließen → Aufnahme **wiederaufnehmbar**.
- **Maximaler Verlust:** wenige Sekunden, nie ein ganzes Segment.
- **Wenig Speicher:** Warnung + optional automatischer, sauberer Stopp statt hartem Abbruch.

## 2) Transkription
- Segment-Status: `pending → in_progress → transcribed → …`; bei Fehler
  `failed → retry(backoff) → (transcribed | dead_letter)`.
- **Idempotenz:** erneute Transkription eines Segments überschreibt dessen Sätze
  deterministisch (kein Duplikat).
- **Isolierung:** ein fehlerhaftes Segment blockiert die übrigen nicht; die Queue läuft weiter.
- **ASR-Guardrails** (Kap. 12): Wiederholungsschleifen werden abgeschnitten und markiert,
  nicht als gültiger Text gespeichert.

## 3) Modell-Lifecycle & Ressourcen (v1-spezifisch)
- **Modell-Ladefehler / OOM:** `ModelManager` fällt auf kleineres Modell zurück (Whisper
  `small` mit Warnung; Summary ggf. vertagen) statt Absturz (Kap. 09).
- **Sequenzielles Laden:** schlägt das Entladen/Laden fehl, wird der Schritt zurückgestellt
  und erneut versucht; nie beide großen Modelle erzwingen.

## 4) Datenbank
- Transaktionen um zusammengehörige Schreibvorgänge; **WAL-Modus** für Robustheit.
- **Migrations-Sicherheit:** Backup der DB-Datei vor jeder Migration; getestete Schritte.

## Einheitliches Fehlermodell
- `Result<T, AppError>`; `AppError { code, userMessage, retryable, details }`.
- Retry-Policy: exponentielles Backoff mit Obergrenze; nach Erschöpfung `dead_letter`
  + sichtbarer, umsetzbarer Hinweis.
- Nutzermeldungen sind fachlich und knapp („Segment 42 konnte nicht transkribiert werden —
  erneut versuchen?"); nie ein Stacktrace in der UI, nie stiller Datenverlust.

## In v1 nicht relevant
Keine Sync-Fehler (kein Sync), keine Sidecar-Health/-Neustarts (kein Sidecar) — beides
kehrt mit den jeweiligen Features (später/v2) zurück.
