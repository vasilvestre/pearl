#!/usr/bin/env bash
# Draws the video: film.blood makes the frames, ffmpeg only encodes them.
# Needs blood 0.0.20 and ffmpeg. Usage: render.sh OUT.mp4
set -euo pipefail
out=$(realpath "$1")
cd "$(dirname "$0")"
blood test
blood build film.main -o ./film
parts=$(mktemp -d)
trap 'rm -rf "$parts"' EXIT
# Six processes draw a part each. PNG inside NUT keeps the parts lossless.
total=1440 step=240
for i in 0 1 2 3 4 5; do
  ./film glyphs.tsv ../bench/overhead.jsonl run.tsv $((i * step)) $(((i + 1) * step)) |
    ffmpeg -v error -f rawvideo -pix_fmt rgba -s 1920x1080 -r 30 -i - -c:v libx264 -qp 0 -preset ultrafast -threads 1 "$parts/$i.mkv" &
  pids[i]=$!
done
for p in "${pids[@]}"; do wait "$p"; done
printf "file '%s'\n" "$parts"/{0,1,2,3,4,5}.mkv > "$parts/list"
ffmpeg -v error -y -f concat -safe 0 -i "$parts/list" -frames:v $total \
  -c:v libx264 -preset slow -crf 16 -threads 4 -pix_fmt yuv420p -movflags +faststart "$out"
