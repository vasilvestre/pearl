#!/usr/bin/env bash
# The copy of the film for the README: under 10 MB, which is GitHub's limit, and with the poster
# as its first frame, because the player shows that one until someone presses play.
# Usage: github.sh OUT.mp4
set -euo pipefail
out=$(realpath "$1")
cd "$(dirname "$0")"
log=$(mktemp -d)
trap 'rm -rf "$log"' EXIT
encode() {
  ffmpeg -v error -y -i pearl.mp4 -i poster.png -filter_complex "[0][1]overlay=enable='eq(n,0)',format=yuv420p" \
    -c:v libx264 -preset slow -b:v 1500k -passlogfile "$log/x264" "$@"
}
encode -pass 1 -f null /dev/null
encode -pass 2 -movflags +faststart "$out"
