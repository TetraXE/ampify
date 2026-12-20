#!/bin/bash
# glass.sh OUT: glassref in light and dark; each of its windows captured without shadow while it waits.
set -u
out=$1
tools=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$out"
for mode in light dark; do
  dark=false
  [ "$mode" = dark ] && dark=true
  osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $dark"
  "$tools/glassref" "$out" "$mode" &
  pid=$!
  for _ in $(seq 1 40); do [ -f "$out/windows-$mode.txt" ] && break; sleep 1; done
  sleep 1
  while read -r name id; do
    screencapture -x -o -l "$id" "$out/glass-$mode-$name.png" && echo "shot glass-$mode-$name"
  done <"$out/windows-$mode.txt"
  touch "$out/done-$mode"
  wait "$pid"
done
