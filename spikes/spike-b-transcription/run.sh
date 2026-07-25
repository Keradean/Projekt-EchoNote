#!/usr/bin/env bash
# Spike B — WEGWERF-Harness. whisper.cpp CPU-only über echtes deutsches Audio.
# Misst Transkript, Wall-Clock, Peak-RSS (VmHWM), Real-Time-Factor. Kein Produktionscode.
#
# Aufruf:  AUDIO=/pfad/aufnahme.ext  MODEL=/pfad/ggml-*.bin  [THREADS=8] ./run.sh
set -euo pipefail
cd "$(dirname "$0")"

AUDIO="${AUDIO:?Bitte AUDIO=/pfad/zur/aufnahme setzen}"
MODEL="${MODEL:?Bitte MODEL=/pfad/zu/ggml-modell.bin setzen}"
THREADS="${THREADS:-8}"
BASE=$HOME/echonote-spike-cache
WCLI="${WCLI:-$BASE/whisper.cpp/build/bin/whisper-cli}"
mtag="$(basename "$MODEL" .bin)"

# 1) Nach 16 kHz mono WAV konvertieren (whisper.cpp-Anforderung).
WAV="$BASE/audio/_spikeb_16k.wav"
echo ">> Konvertiere -> 16 kHz mono WAV"
ffmpeg -y -loglevel error -i "$AUDIO" -ar 16000 -ac 1 -c:a pcm_s16le "$WAV"
DUR=$(ffprobe -v error -show_entries format=duration -of default=nokey=1:noprint_wrappers=1 "$WAV")
echo ">> Audiolänge: ${DUR}s   Modell: $mtag   Threads: $THREADS (CPU-only)"

OUTBASE="transcript_${mtag}"
start=$(date +%s.%N)
"$WCLI" -m "$MODEL" -f "$WAV" -l de -otxt -of "$OUTBASE" -t "$THREADS" \
  >"stderr_${mtag}.log" 2>&1 &
pid=$!
peak_kb=0
while kill -0 "$pid" 2>/dev/null; do
  v=$(grep -m1 VmHWM /proc/$pid/status 2>/dev/null | awk '{print $2}' || true)
  [ -n "${v:-}" ] && [ "$v" -gt "$peak_kb" ] 2>/dev/null && peak_kb=$v
  sleep 0.3
done
wait "$pid" || true
end=$(date +%s.%N)

wall=$(awk "BEGIN{printf \"%.1f\", $end-$start}")
peak_mb=$(awk "BEGIN{printf \"%.0f\", $peak_kb/1024}")
rtf=$(awk "BEGIN{printf \"%.2f\", ($end-$start)/$DUR}")     # <1 = schneller als Echtzeit
xrt=$(awk "BEGIN{printf \"%.2f\", $DUR/($end-$start)}")     # >1 = x-mal schneller als Echtzeit
echo
echo ">> Wall-Clock: ${wall}s   Peak-RSS: ${peak_mb} MB"
echo ">> RTF: ${rtf}  (×Echtzeit: ${xrt})   Transkript: ${OUTBASE}.txt"
printf '%s\t%s\taudio=%ss\twall=%ss\tRTF=%s\txRT=%s\tpeakRSS=%sMB\n' \
  "$(date -Iseconds)" "$mtag" "$DUR" "$wall" "$rtf" "$xrt" "$peak_mb" >> metrics.tsv