# 17 — Risikoanalyse

Bewertung: Eintrittswahrscheinlichkeit (W) × Auswirkung (A), je niedrig/mittel/hoch.

## Technische Risiken
| Risiko | W | A | Gegenmaßnahme |
|--------|---|---|---------------|
| Whisper-Halluzinationen bei Stille/Rauschen | Hoch | Hoch | VAD-Gate + Logprob-Schwellen + `[Unklare Passage]` (Kap. 11) |
| Datenverlust bei Langzeitaufnahme/Crash | Mittel | Hoch | Segment-`fsync`/Finalisierung + PCM-Ringpuffer + Recovery (Kap. 13) |
| Sidecar-Packaging (Python) fragil je OS | Mittel | Mittel | PyInstaller-Builds in CI je Plattform; FFI-Fallback (Kap. 9/13) |
| Mobile-Ressourcen zu klein für Modelle | Hoch | Mittel | Hardware-adaptive Modellwahl, Degradation (Kap. 9) |
| Isar/DB-Wahl veraltet | — | — | vermieden: Drift/SQLite gewählt (Kap. B-5) |
| sqlite-vec/FFI-Reife | Mittel | Mittel | Kapselung hinter Repo-Interface; FTS5 als robuster Fallback |
| GPU-Treiber-Vielfalt (CUDA/Vulkan) | Mittel | Mittel | CPU-Fallback, klare Anforderungen, Erkennung (Kap. 9) |
| Diarization-Genauigkeit | Mittel | Mittel | optionales Feature, als Vorschlag/markiert statt hart |

## Produkt-/UX-Risiken
| Risiko | W | A | Gegenmaßnahme |
|--------|---|---|---------------|
| Nutzer erwartet „perfekte“ KI-Fakten | Hoch | Mittel | Confidence sichtbar, Quellenpflicht, Nutzerbestätigung |
| Falsche Kalendertermine | Mittel | Hoch | nie automatisch; Schwelle ≥95 % + Bestätigung (Kap. 11) |
| Komplexität überfordert Nutzer | Mittel | Mittel | MVP-Fokus, progressive Disclosure |

## Sicherheits-/Datenschutz-Risiken
| Risiko | W | A | Gegenmaßnahme |
|--------|---|---|---------------|
| Geräteverlust → Datenzugriff | Mittel | Hoch | SQLCipher + Secure-Store-Key + Passcode (Kap. 8) |
| Ungewollter Cloud-Upload | Niedrig | Hoch | kein Default-Netz; Opt-in mit Warnung |
| Kompromittierter Sync-Server | Niedrig | Hoch | E2E-Verschlüsselung, nur Chiffrat (Kap. 8/10) |
| Modell-Supply-Chain | Niedrig | Hoch | Signatur-/Hash-Prüfung (Kap. 9) |

## Projekt-/Skalierungsrisiken
| Risiko | W | A | Gegenmaßnahme |
|--------|---|---|---------------|
| Scope-Explosion (viele Features) | Hoch | Mittel | strikte Roadmap-Stufen (Kap. 16) |
| Wartbarkeit bei Wachstum | Mittel | Hoch | Clean Architecture, Interface-Kopplung, Tests |
| Zwei Ausführungspfade (Sidecar/FFI) doppelte Arbeit | Mittel | Mittel | gemeinsames `AiGateway`-Interface, geteilte Tests |

## Top-3 zu überwachen
1. **Halluzinationen/Confidence** — Kernversprechen des Produkts.
2. **Datenintegrität der Aufnahme** — Vertrauensbasis für Langzeitnutzung.
3. **Sidecar-Packaging/Portabilität** — größter technischer Umsetzungs-Unsicherheitsfaktor.
