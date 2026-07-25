# EchoNote — Architektur-Dokumentation

> Lokale, datenschutzorientierte KI-Wissensplattform (Audio → Transkript → Suche →
> Zusammenfassung). Prinzipien: **keine Halluzinationen · Privacy-First · Offline-First**.

## Aktueller Stand
Die Planung ist bis **Phase 2 (v1-Architektur)** fortgeschritten. Maßgeblicher Lesepfad:

1. [MVP-Scope](00-MVP-SCOPE.md) — v1-Definition, Nicht-Ziele, FLOOR/CEILING (freigegeben)
2. [B — Technologieentscheidungen](B-technologieentscheidungen.md) — 8 Kernentscheidungen (freigegeben)
3. [Phase-1-Spikes](../../spikes/PHASE-1-SUMMARY.md) — validierte Annahmen (7B, turbo, sequenzielles Laden, sidecar-frei)
4. **v1-Architektur-Kapitel** (unten) · Gesamtfassung: [EchoNote-Architektur-Gesamt.md](../EchoNote-Architektur-Gesamt.md)

## Kapitel-Status

### v1-fokussiert (Phase 2, aktuell)
| # | Kapitel | Inhalt |
|---|---------|--------|
| 01 | [Executive Summary](01-executive-summary.md) | v1-Scope, Entscheidungen, Spike-Bestätigungen |
| 02 | [Gesamtarchitektur](02-gesamtarchitektur.md) | Clean Architecture, **sidecar-frei**, `AiEngine`, sequenzielles Laden |
| 03 | [Komponentenübersicht](03-komponentenuebersicht.md) | v1-Komponenten + „NICHT in v1" |
| 04 | [Datenfluss](04-datenfluss.md) | v1-Pipeline, Zustandsmaschinen |
| 05 | [Datenmodell](05-datenmodell.md) | Plain-SQLite, v1-Entitäten, FTS5 |
| 06 | [Interne Schnittstellen](06-api-konzept.md) | Dart-Verträge, `NativeAiEngine` (kein Sidecar) |
| 08 | [Sicherheitskonzept](08-sicherheitskonzept.md) | Offline/Privacy; Verschlüsselung → v1.1 |
| 09 | [Offline & Modell-Tiering](09-offline-strategie.md) | v1-Modelle, sequenzielles Laden, Degradation |
| 11 | [KI-Pipeline](11-ki-pipeline.md) | Anti-Halluzination, Confidence, Summary |
| 12 | [Qualitätskontrolle](12-qualitaetskontrolle.md) | Confidence-Markierung, ASR-Guardrails |
| 13 | [Fehlerbehandlung](13-fehlerbehandlung.md) | Aufnahme-Recovery, Retry, Modell-Lifecycle |
| 15 | [Projektstruktur](15-projektstruktur.md) | Monorepo (v1-Teilmenge), Package-Verantwortung |
| 16 | [Roadmap](16-roadmap.md) | v1 → v1.1 → v2 → später |

### Außerhalb v1-Scope — noch Alt-Entwurf (nicht v1-überarbeitet)
| # | Kapitel | Grund |
|---|---------|-------|
| 07 | `07-modulbeschreibung.md` | in Kap. 15 (v1) aufgegangen |
| 10 | `10-synchronisationskonzept.md` | Sync = „später" |
| 14 | `14-logging-monitoring.md` | bei Bedarf v1-leicht nachziehen |
| 17 | `17-risikoanalyse.md` | Vollausbau-Sicht |
| 18 | `18-performance.md` | Vollausbau-Sicht |
| 19 | `19-skalierung.md` | Vollausbau-Sicht |
| 20 | `20-empfehlungen.md` | Vollausbau-Sicht |

> Diese Alt-Entwürfe stammen aus einer frühen Session (Vollausbau) und werden **nicht
> gelöscht, bis sie ggf. ersetzt** werden. Für v1 sind sie nicht maßgeblich.

## Bewertungsprioritäten (durchgängig)
Datenschutz > Zuverlässigkeit > Datenqualität > Offlinefähigkeit > Wartbarkeit >
Performance > Skalierbarkeit > Entwicklungsgeschwindigkeit > Kosten.

## Hardware-Profile
- **CEILING** (Dev): RTX 4080 16 GB, 16C/32T, 31 GiB — Obergrenze, nicht Zielwert.
- **FLOOR** (maßgeblich): 16 GB RAM, **CPU-only**, keine dGPU. v1 muss hier akzeptabel laufen.
