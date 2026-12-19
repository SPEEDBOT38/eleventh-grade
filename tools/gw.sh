#!/bin/bash
# Queue for WINDOWED Godot runs: two at a time on this machine (RAM). Usage: bash tools/gw.sh <timeout_s> <game args...>
# For FPS numbers use an exclusive run (take both locks), never this. 
# ponytail: mkdir locks, stale after 11 min; a real job queue if this ever runs on more than one box.
B="${TMPDIR:-/tmp}/eg_godot_window.lock"
G="/c/Users/divya/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe"
t=$1; shift
L=""
while [ -z "$L" ]; do
  for c in "$B" "$B.2"; do
    [ -n "$(find "$c" -maxdepth 0 -mmin +11 2>/dev/null)" ] && rm -rf "$c" 2>/dev/null
    mkdir "$c" 2>/dev/null && { L="$c"; break; }
  done
  [ -z "$L" ] && sleep 1
done
trap 'rmdir "$L" 2>/dev/null' EXIT
timeout "$t" "$G" --path /c/Users/divya/eleventh-grade -- "$@" --fresh --nosave; x=$?
echo "exit=$x"; exit $x
