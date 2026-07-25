# 14 — Logging- und Monitoring-Konzept

## Grundsatz
Beobachtbarkeit **ohne Datenschutzbruch**: Logging ist standardmäßig **lokal**,
strukturiert und frei von sensiblen Inhalten. Jede Übertragung nach außen ist **opt-in**.

## Logging
- **Strukturiert** (JSON-Zeilen), mit Feldern: Zeit, Level, Modul, Ereignis,
  Korrelation-ID (z. B. recording_id/segment_id), Dauer.
- **Level:** trace/debug/info/warn/error; produktiv `info` aufwärts.
- **Rotation:** größenbasierte Rotation + Aufbewahrungslimit; lokal im App-Verzeichnis.
- **Redaction:** **keine** Transkript-Inhalte, Klartext-Audio, Schlüssel oder
  personenbezogenen Daten im Log; nur IDs/Metriken.
- **Contracts in `common`:** Module loggen gegen ein Interface, nicht gegen eine
  konkrete Implementierung (testbar, austauschbar).

## Metriken (lokal)
- Aufnahme: Dauer, Segmentanzahl, Verluste (=0 erwartet), Drop-Frames.
- Transkription: Durchsatz (x-Echtzeit), Fehler-/Retry-Rate, mittlere Confidence.
- Ressourcen: RAM/GPU-Auslastung, Modell-Ladezeiten.
- Anzeige in einem **lokalen Diagnose-Panel**; kein automatischer Versand.

## Crash-Reporting
- **Lokal:** Absturzberichte werden lokal gespeichert (mit Redaction) und beim nächsten
  Start zur Recovery genutzt.
- **Optional Cloud:** Versand nur nach ausdrücklicher Zustimmung; Berichte enthalten
  keine Nutzerinhalte, nur technische Kontexte (Stacktrace, Geräteklasse, Versionen).

## Telemetrie (opt-in, aus per Default)
- Aggregierte, anonyme Nutzungs-/Performance-Metriken **nur** bei aktiver Zustimmung.
- Transparente In-App-Anzeige, was gesendet würde; jederzeit widerrufbar.

## Sidecar-Beobachtbarkeit (Desktop)
- Der Sidecar loggt lokal im selben Format; `/health` liefert Modell-/Ressourcenstatus.
- Sidecar-Logs sind der App zugänglich für ein einheitliches Diagnosebild.

## Auditierbarkeit sicherheitsrelevanter Aktionen
- Ereignisse wie „Cloud-Transkription aktiviert“, „Sync eingerichtet“, „Projekt
  gelöscht (Krypto-Shredding)“ werden lokal protokolliert, damit der Nutzer
  nachvollziehen kann, wann welche datenschutzrelevante Aktion geschah.
