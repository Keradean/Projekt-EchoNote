# REPORT — Spike C: Desktop-Sidecar (minimal lauffähig)

> **Status: ABGESCHLOSSEN. PASS.** Loopback-only + Token-Auth + Orchestrierung des nativen
> llama-cli funktionieren — ohne jede Abhängigkeit (nur Python-stdlib).

## Frage
Ist das Ausführungsmodell aus Entscheidung 6 (Desktop-Python-Sidecar, lokale
Loopback-API, token-authentifiziert) **minimal lauffähig** und sicher isoliert?

## Aufbau
- `spike-c-sidecar/sidecar.py` — **nur stdlib** (`http.server`), bindet `127.0.0.1`,
  Bearer-Token, Endpunkte `/health` und `/summarize` (orchestriert natives `llama-cli`).
- `spike-c-sidecar/run_c.sh` — Testreihe mit zufälligem prozesslokalem Token.
- Grund für stdlib: Python 3.14 + kein `pip` → FastAPI/uvicorn nicht ohne Weiteres
  installierbar. Der Spike prüft ohnehin die **Mechanik** (Bindung/Auth/Prozess), nicht
  das Framework.

## Ergebnisse
| Test | Erwartet | Ergebnis |
|------|----------|----------|
| `GET /health` | 200 | ✅ `{"status":"ok",...}` |
| `POST /summarize` ohne Token | 401 | ✅ 401 |
| `POST /summarize` falscher Token | 401 | ✅ 401 |
| Socket-Bindung (`ss -ltnp`) | nur `127.0.0.1` | ✅ `LISTEN 127.0.0.1:8765` (nicht `0.0.0.0`) |
| Zugriff über LAN-IP (192.168.178.66) | verweigert | ✅ `HTTP 000` (connection refused) |
| `POST /summarize` mit Token | echte Zusammenfassung | ✅ llama-cli aufgerufen, Antwort geliefert |

Beispielantwort (Orchestrierung, 3B): *„Die Klausur am 15. Mai um 10 Uhr findet in
Hörsaal B statt. Das Übungsblatt wird wahrscheinlich nächste Woche verteilt."* — Datum der
Klausur korrekt übernommen, unsicherer Abgabetermin als „wahrscheinlich" belassen (kein
erfundenes Datum).

## Konsequenzen für die Architektur
1. **Sidecar-Mechanik ist unkritisch:** Loopback-Isolation + Token-Auth + externe
   Nichterreichbarkeit funktionieren wie in Entscheidung 6/Kap. 08 vorgesehen, sogar
   dependency-frei. Kein Umsetzungsrisiko an dieser Stelle.
2. **Wichtige v1-Erkenntnis (Zusammenspiel mit Spike A/B):** Da natives **whisper.cpp +
   llama.cpp** auf dem **CPU-only-FLOOR** bereits gut laufen (A: 7B-Summary treu; B: turbo
   transkribiert gut), braucht **v1 auf Linux-Desktop den Python-Sidecar NICHT** auf dem
   kritischen Pfad. Die App kann die nativen Engines direkt via **FFI/Subprozess** treiben.
   → **Der Sidecar rutscht in v2/CEILING**, wo er seine eigentliche Rechtfertigung hat:
   faster-whisper auf GPU, Diarization/OCR (Python-Ökosystem). Für v1 vereinfacht das die
   Auslieferung erheblich (kein Python-Bundling/PyInstaller nötig).
3. **Produktions-Hinweis:** CLI-stdout-Scraping (hier für den Spike) ist unsauber (Banner
   im Output). Produktiv: llama.cpp/whisper.cpp **als Bibliothek via FFI** (oder deren
   Server-Modus) statt CLI-Parsing.

## Caveats
- Minimaler stdlib-Server ≠ Produktions-Sidecar (kein TLS nötig bei loopback, aber Prod
  bräuchte saubere Fehlerbehandlung, Lifecycle-Management, Health/Restart — Kap. 13/14).
- Orchestrierung hier über Subprozess + Tempfiles; Prod nutzt FFI.
