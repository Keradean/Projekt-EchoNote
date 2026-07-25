# 19 — Skalierungs- und Erweiterungskonzept

„Skalierung“ meint hier zweierlei: **Erweiterbarkeit** der Fähigkeiten und
**Wachstum** auf viele Nutzer/Teams — beides ohne Bruch des lokalen, datenschutz-
orientierten Kerns.

## Prinzip: Erweitern hinter stabilen Interfaces
Alle Fähigkeiten liegen hinter Domain-Interfaces (`AiGateway`, `TranscriptionEngine`,
`SyncEngine`, …). Neue Varianten sind neue Implementierungen — die Fachlogik bleibt
unberührt. Das ist die Grundlage jeder folgenden Erweiterung.

## Erweiterungsachsen
| Achse | Umsetzung ohne Kernbruch |
|-------|--------------------------|
| **Mehrere KI-Modelle** | `model_manager` + GGUF/ONNX-Registry; Auswahl je Aufgabe/Gerät |
| **Plugins** | definierte Extension-Points (z. B. Custom-Extraction, Export-Formate) hinter Interfaces |
| **Eigene Transkriptionsmodelle** | zusätzliche `TranscriptionEngine`-Impl. (z. B. Parakeet/NeMo) |
| **Mehrere Sprachen** | Sprach-Parameter durchgängig; mehrsprachige Modelle bereits gewählt |
| **Teamfunktionen** | optionaler Backend-Sync-Layer (self-hostable), rollenbasiert |
| **Cloud** | optionaler, self-hostbarer Backend hinter `SyncEngine`; niemals Pflicht |
| **Web-App** | Flutter-Web als weiterer App-Client auf denselben Packages |
| **REST-API / CLI / MCP-Server** | dünne Adapter über dieselben Domain-Use-Cases |
| **Agenten** | MCP-Server exponiert Fähigkeiten (Suche, Extraction) für Agenten |

## Nutzer-/Datenwachstum (lokal)
- Ein Nutzer, viele Projekte/Stunden: append-only Segmente, indizierte DB, paginierte
  Abfragen skalieren gut auf einem Gerät.
- Sehr große Korpora: bei Bedarf FAISS als alternativer Vektor-Store hinter demselben
  Interface (Kap. B-8), ohne Datenmodell-Änderung.

## Team-/Mehrgeräte-Wachstum (optional, Enterprise)
- Backend-Sync-Layer (Appwrite/Supabase, self-hostable) hinter `SyncEngine`:
  clientseitige E2E-Verschlüsselung bleibt, Server sieht nur Chiffrat.
- Skalierung des Backends ist klassische Serverskalierung (horizontal), **entkoppelt**
  vom lokalen Client; der lokale Betrieb funktioniert weiterhin ohne Backend.

## „Millionen Nutzer“ — was das konkret bedeutet
Da die Verarbeitung **auf dem Gerät** stattfindet, skaliert die *Rechenlast* automatisch
mit den Geräten der Nutzer — es gibt keinen zentralen Inferenz-Flaschenhals. Zentrale
Komponenten (optionaler Sync/Backend, Modell-Distribution, Update-Server) sind
zustandsarm bzw. CDN-/Objektspeicher-basiert und dadurch gut horizontal skalierbar.

## Nicht tun (bewusst)
- Keine zentrale Pflicht-Cloud, kein Server-seitiger Zwangs-Inferenzpfad — das würde
  Datenschutz-/Offline-Prinzip und Kostenstruktur untergraben.
