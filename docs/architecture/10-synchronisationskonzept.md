# 10 — Synchronisationskonzept

## Grundsatz
Sync ist **optional** und **niemals Voraussetzung**. Default ist reiner Lokalbetrieb.
Aktivierter Sync ist **Ende-zu-Ende-verschlüsselt**; der Anbieter sieht nur Chiffrat.

## Architektur: abstrakte Sync-Schicht
Die App spricht nur `SyncEngine` an. Konkrete Provider sind austauschbar:

```
SyncEngine (Interface)
   ├── FileFolderSync   (Default: Nextcloud/WebDAV/Syncthing/beliebiger Ordner)
   ├── WebDavSync       (direkte WebDAV-Anbindung)
   └── (später) BackendSync  (Appwrite/Supabase, self-hostable) — Team/Live
```

## Default: dateibasierter Sync (nutzt die Projekt-als-Ordner-Struktur)
- Der Projektordner (`audio/`, `transcript/`, `summary/`, …) liegt in einem
  synchronisierten Verzeichnis. EchoNote schreibt nur Dateien; die eigentliche
  Übertragung erledigt die Nutzer-Infrastruktur.
- **Manifest je Projekt:** `metadata.json` + Datei-Hashes bilden ein Manifest zur
  Änderungs-/Konflikterkennung.
- **E2E:** Nutzdaten werden vor dem Schreiben in den Sync-Ordner verschlüsselt
  (AES-256-GCM, Schlüssel aus nutzergesteuerter Passphrase, Kap. 08).

## Konfliktlösung
- **Erkennung:** Vergleich lokaler vs. remote Manifest-Hashes je Datei/Datensatz.
- **Segmente/Audio:** append-only und immutabel (part_NNN.opus werden nie verändert) →
  praktisch konfliktfrei; nur Neuzugänge werden gemischt.
- **Transkript/Wissen (veränderlich):** Strategie **Last-Writer-Wins mit
  Versionsstempel** als Default; bei echten Kollisionen **Konfliktkopie** +
  Nutzerhinweis statt stillem Überschreiben.
- **Löschungen:** als Tombstones im Manifest, um versehentliches Wiederauferstehen zu
  vermeiden.

## Datenschutz-Eigenschaften
- Kein Klartext beim Anbieter; Dateinamen/Struktur können optional zusätzlich
  verschleiert werden.
- Firebase o. Ä. sind ausgeschlossen (Daten bei Dritten; Kap. B-7).

## Ausbaustufe (später, Enterprise)
- Ein optionaler, **self-hostbarer** Backend-Layer (Appwrite/Supabase) hinter derselben
  `SyncEngine` ermöglicht Echtzeit-/Team-Sync, weiterhin mit clientseitiger
  Verschlüsselung und Region-Wahl (Kap. 19).
