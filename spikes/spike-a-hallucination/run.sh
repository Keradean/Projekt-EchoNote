#!/usr/bin/env bash
# Spike A — WEGWERF-Harness. Kleines GGUF via llama.cpp (CPU-only) über das deutsche
# Testtranskript. Misst Wall-Clock + Peak-RSS (VmHWM aus /proc). Kein Produktionscode.
#
# Aufruf:  MODEL=/pfad/modell.gguf [THREADS=8] [LLAMACLI=/pfad/llama-cli] ./run.sh
set -euo pipefail
cd "$(dirname "$0")"

MODEL="${MODEL:?Bitte MODEL=/pfad/zum/modell.gguf setzen}"
THREADS="${THREADS:-8}"                         # FLOOR-nah: ~4-8 Kerne
CTX="${CTX:-4096}"
NPREDICT="${NPREDICT:-800}"
LLAMACLI="${LLAMACLI:-$HOME/echonote-spike-cache/llama.cpp/build/bin/llama-cli}"
tag="$(basename "$MODEL" .gguf)"
OUT="output_${tag}.txt"
ERR="stderr_${tag}.log"

# Vollständigen User-Turn bauen: Prompt-Vorlage + Transkript + Abschluss.
FULL="$(mktemp)"; trap 'rm -f "$FULL"' EXIT
{ cat user_prompt.txt; cat transcript_de.txt; printf -- '---\n'; } > "$FULL"

echo ">> Modell:   $MODEL"
echo ">> Runtime:  $LLAMACLI (CPU-only, -ngl 0)"
echo ">> Threads:  $THREADS   Ctx: $CTX   maxTok: $NPREDICT   Temp: 0"
echo ">> Ausgabe:  $OUT"
echo

start=$(date +%s.%N)
# -st single-turn (nutzt Chat-Template via --jinja), -sysf System-Prompt, -f User-Turn.
"$LLAMACLI" \
  -m "$MODEL" \
  -ngl 0 \
  -t "$THREADS" \
  -c "$CTX" \
  -n "$NPREDICT" \
  --temp 0 \
  --jinja -st --no-display-prompt \
  -sysf system_prompt.txt \
  -f "$FULL" \
  >"$OUT" 2>"$ERR" &
pid=$!

# Peak-RSS pollen (VmHWM ist monoton = Spitzenwert).
peak_kb=0
while kill -0 "$pid" 2>/dev/null; do
  if v=$(grep -m1 VmHWM /proc/$pid/status 2>/dev/null | awk '{print $2}'); then
    [ -n "${v:-}" ] && [ "$v" -gt "$peak_kb" ] 2>/dev/null && peak_kb=$v
  fi
  sleep 0.3
done
wait "$pid" || true
end=$(date +%s.%N)

wall=$(awk "BEGIN{printf \"%.1f\", $end-$start}")
peak_mb=$(awk "BEGIN{printf \"%.0f\", $peak_kb/1024}")
echo
echo ">> Wall-Clock: ${wall}s"
echo ">> Peak-RSS:   ${peak_mb} MB (VmHWM)"
echo ">> Antwort:    $OUT   |   stderr: $ERR"
printf '%s\t%s\twall=%ss\tpeakRSS=%sMB\n' "$(date -Iseconds)" "$tag" "$wall" "$peak_mb" >> metrics.tsv