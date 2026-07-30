# 08 — Sicherheitskonzept (v1)

> **v1-fokussierte Fassung (Phase 2).** Grundlage: `00-MVP-SCOPE.md`,
> `B-technologieentscheidungen.md`, `spikes/PHASE-1-SUMMARY.md`. Ersetzt den früheren Entwurf.

## v1-Schutzhaltung: Offline + Lokal als primärer Datenschutz
In v1 ergibt sich Datenschutz vor allem daraus, dass **nichts das Gerät verlässt**:
keine Cloud, kein Upload, kein Sidecar, kein Netz im Betrieb. Der einzige Netzvorgang ist
der **einmalige, nutzerbestätigte Modell-Download** (Größe + Quelle anzeigen, SHA-256
prüfen). Für einen Einzelnutzer auf dem eigenen Linux-Rechner ist das die pragmatische
Datenschutz-Basislinie.

## Berechtigungen (Minimalprinzip)
- **Mikrofon:** nur während der Aufnahme; klarer Aufnahmeindikator.
- **Dateisystem:** nur der vom Nutzer gewählte Speicher-/Projektordner.
- **Netzwerk:** nur für den bestätigten Modell-Download; sonst keine ausgehenden Verbindungen.

## Verschlüsselung at rest — **v1.1 (erstes Folge-Ticket)**
v1 speichert **Plain-SQLite** (unverschlüsselt), damit der Kernloop nicht durch orthogonale
Krypto-Klempnerei blockiert wird. **Direkt danach (v1.1):**
- **SQLCipher** (AES-256) für die gesamte DB.
- **Schlüsselverwaltung** über **libsecret** (Linux Secret Service); optionaler App-Passcode
  via Argon2id.
- Das v1-Schema ist so gewählt, dass die Umstellung nur die Datei-/Key-Ebene betrifft.

Bis dahin schützt die Aufnahme-/Transkriptdaten die **Geräte-/Dateisystemverschlüsselung**
des Nutzers (übliche Full-Disk-Encryption).

## Sicheres Löschen
Ein Projekt löschen entfernt **DB-Datensätze samt beiden Suchindizes** und die
**Audiodateien seiner Aufnahmen**. Ab v1.1 (mit Verschlüsselung) kommt Krypto-Shredding des
Projekt-Schlüssels hinzu, sodass verschlüsselte Restkopien wertlos werden.

**Präzisiert in M7** (Code wich begründet vom früheren Wortlaut „Projekt-Ordner" ab):
- v1 legt Audio in **einem gemeinsamen** Ordner ab, nicht je Projekt. Gelöscht werden
  deshalb gezielt die Segmentdateien der betroffenen Aufnahmen, kein Verzeichnis. Ein
  `rm -r` auf einen geteilten Speicherort wäre der gefährlichere Weg.
- **Exportierte Dateien bleiben liegen.** Sie sind Artefakte des Nutzers, oft längst
  anderswo. Die Bestätigung verspricht deshalb „**im Programm** gelöscht" — Datenbank,
  Suchindizes, Audio — und nicht „überall".
- Reihenfolge: **erst Dateien, dann Datenbank.** Scheitert eine Dateilöschung, bleibt der
  Datensatz sichtbar und der Vorgang wiederholbar; andersherum bliebe eine **unsichtbare**
  Audiodatei zurück. Bei einer Datenschutzfunktion ist der sichtbare Rest der bessere
  Fehlerfall — er wird zudem in der Rückmeldung benannt, statt als Erfolg zu gelten.

## DSGVO-Grundlagen (v1)
- **Datensparsamkeit/Lokalität:** Verarbeitung ausschließlich lokal.
- **Portabilität:** vollständiger Export als **MD/JSON**.
- **Löschung:** sicheres Projekt-Löschen (s. o.).

## Bewusst NICHT in v1
- E2E-Sync-Verschlüsselung (kein Sync in v1) → mit Sync „später".
- Sidecar-Härtung (Loopback/Token) → mit Sidecar in v2 (Mechanik in Spike C validiert).
- Vollständiges DSGVO-/AV-Konzept (Cloud/Team) → „später", nur bei Produkt/Cloud relevant.
