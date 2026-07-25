#!/usr/bin/env bash
# Spike C — WEGWERF-Test des minimalen Sidecars: loopback-Bindung, Token-Auth, Orchestrierung.
set -uo pipefail
cd "$(dirname "$0")"
PORT="${SIDE_PORT:-8765}"
TOKEN="$(head -c16 /dev/urandom | od -An -tx1 | tr -d ' \n')"   # zufälliges, prozesslokales Secret

echo ">> Starte Sidecar (127.0.0.1:$PORT), Token=${TOKEN:0:8}…"
SIDE_PORT="$PORT" SIDE_TOKEN="$TOKEN" python3 sidecar.py &
SPID=$!
trap 'kill $SPID 2>/dev/null' EXIT
# auf Readiness warten
for i in $(seq 1 20); do curl -sf "http://127.0.0.1:$PORT/health" >/dev/null 2>&1 && break; sleep 0.3; done

echo; echo "== Test 1: /health (offen) =="
curl -s "http://127.0.0.1:$PORT/health"; echo

echo; echo "== Test 2: /summarize OHNE Token -> erwartet 401 =="
curl -s -o /dev/null -w "HTTP %{http_code}\n" -X POST "http://127.0.0.1:$PORT/summarize" \
  -H "Content-Type: application/json" -d '{"text":"x"}'

echo; echo "== Test 3: /summarize MIT falschem Token -> erwartet 401 =="
curl -s -o /dev/null -w "HTTP %{http_code}\n" -X POST "http://127.0.0.1:$PORT/summarize" \
  -H "Authorization: Bearer falsch" -H "Content-Type: application/json" -d '{"text":"x"}'

echo; echo "== Test 4: Bindung nur auf 127.0.0.1? (ss) =="
ss -ltnp 2>/dev/null | grep ":$PORT" || echo "(ss ohne Treffer)"

echo; echo "== Test 5: Zugriff über LAN-IP -> erwartet Connection refused =="
LANIP="$(ip route get 1.1.1.1 2>/dev/null | awk '{print $7; exit}')"
if [ -n "${LANIP:-}" ] && [ "$LANIP" != "127.0.0.1" ]; then
  echo "LAN-IP: $LANIP"
  curl -s -o /dev/null -w "HTTP %{http_code}\n" --max-time 3 "http://$LANIP:$PORT/health" \
    || echo "-> verweigert/timeout (korrekt: nicht extern erreichbar)"
else
  echo "(keine LAN-IP ermittelt — übersprungen)"
fi

echo; echo "== Test 6: /summarize MIT Token -> echte Orchestrierung (llama-cli) =="
REQ='{"text":"Die Klausur findet am 15. Mai um 10 Uhr in Hoersaal B statt. Das Uebungsblatt gebe ich vielleicht naechste Woche aus, das Datum reiche ich nach."}'
curl -s -X POST "http://127.0.0.1:$PORT/summarize" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d "$REQ" \
  | python3 -c "import sys,json;print(json.load(sys.stdin).get('summary','(keine Antwort)'))"

echo; echo ">> Fertig."
