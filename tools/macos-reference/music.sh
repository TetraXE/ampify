#!/bin/bash
# music.sh light|dark OUT: macOS's Music app in that appearance at a fixed window size. For each view: the accessibility
# tree (frames, fonts, colours of the texts), the names of every element, and a capture of the window without shadow.
set -u
mode=$1
out=$2
tools=$(cd "$(dirname "$0")" && pwd)
ax="$tools/axdump"
B=com.apple.Music
mkdir -p "$out"

dark=false
[ "$mode" = dark ] && dark=true
osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $dark"

open -a Music
for _ in $(seq 1 40); do "$ax" winid $B >/dev/null 2>&1 && break; sleep 1; done
sleep 5

shot() {
  "$ax" tree $B "$out/music-$mode-$1.json" >/dev/null 2>&1 || true
  "$ax" texts $B >"$out/music-$mode-$1-names.txt" 2>/dev/null || true
  if id=$("$ax" winid $B 2>/dev/null); then
    screencapture -x -o -l "$id" "$out/music-$mode-$1.png"
  else
    screencapture -x "$out/music-$mode-$1-screen.png"
  fi
  echo "shot music-$mode-$1"
}

shot first
# The first launch's welcome, offers and notices.
for _ in 1 2 3 4 5 6; do
  "$ax" press $B '^(Start Listening|Continue|Not Now|Agree|OK|Get Started|Close|Done|Skip|No Thanks|Later|Dismiss|Allow)$' >/dev/null 2>&1 || break
  sleep 2
done
"$ax" frame $B 80 40 1180 664 || true
sleep 2

shot home
"$ax" select $B '^Home$' >/dev/null 2>&1 && sleep 3 && shot home-selected

# A local album: Music adds the files to the library and plays the first, which fills the player.
if [ -d "$tools/tracks" ] && [ "$mode" = light ]; then
  open -a Music "$tools"/tracks/*.m4a
  sleep 10
fi
"$ax" press $B '^(Not Now|Continue|OK|Done|Close)$' >/dev/null 2>&1 || true
shot playing
if "$ax" select $B '^Albums$' >/dev/null 2>&1; then
  sleep 4
  shot albums
  if "$ax" press $B '^Reference' >/dev/null 2>&1 || "$ax" select $B '^Reference' >/dev/null 2>&1; then
    sleep 4
    shot album
    "$ax" select $B '^Crissy Field' >/dev/null 2>&1 && sleep 2 && shot album-selected
  fi
fi
"$ax" select $B '^Songs$' >/dev/null 2>&1 && sleep 4 && shot songs
"$ax" select $B '^Artists$' >/dev/null 2>&1 && sleep 4 && shot artists
"$ax" select $B '^New$' >/dev/null 2>&1 && sleep 4 && shot new
"$ax" select $B '^Search$' >/dev/null 2>&1 && sleep 4 && shot search
if "$ax" search $B 'Cruel World Holly Humberstone' >/dev/null 2>&1; then
  sleep 7
  shot results
  if "$ax" press $B '^Cruel World' >/dev/null 2>&1 || "$ax" select $B '^Cruel World' >/dev/null 2>&1; then
    sleep 7
    shot album
    "$ax" select $B '^To Love Somebody' >/dev/null 2>&1 && sleep 2 && shot album-selected
  fi
fi
"$ax" frame $B 80 40 900 600 || true
sleep 3
shot narrow
osascript -e 'quit app "Music"' || true
sleep 3
