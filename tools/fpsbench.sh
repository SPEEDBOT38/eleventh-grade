#!/bin/bash
# Uncapped frame-rate benchmark of every screen type. Usage: bash tools/fpsbench.sh [out_file] [only_regex]
# Run it ALONE (no other Godot window). Each line: scenario, median fps, lowest 2-second fps, worst single frame ms, draw calls.
G="/c/Users/divya/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe"
out="${1:-/tmp/fpsbench.txt}"; only="${2:-.}"; : > "$out"
run() { # name seconds args...
  n=$1; q=$2; shift 2
  echo "$n" | grep -qE "$only" || return
  timeout $((q + 25)) "$G" --disable-vsync --path /c/Users/divya/eleventh-grade -- "$@" --fpslog --quit=$q --fresh --nosave 2>&1 | grep FPSLOG | tail -n +3 | python -c '
import re,sys,statistics as st
L=sys.stdin.readlines()
g=lambda k:[float(re.search(k+r"=([\d.]+)",l).group(1)) for l in L] or [0]
print("%-12s med=%4d low=%4d worst=%6.1fms draws=%4d n=%d" % (sys.argv[1],st.median(g("fps")),min(g("fps")),max(g("worst")),st.median(g("draws")),len(L)))
' "$n" >> "$out"
  tail -1 "$out"
}
run menu 12
for s in 2 7 11 15 19 32 39 42 48 54 77 86; do run "walk_$s" 14 --step=$s --sim=right; done
run canteen_22 12 --step=22
run select_24 12 --step=24
for s in 9 13 17 25 30 34 45 57 59 74 80 90; do run "fight_$s" 22 --step=$s --ai; done
for s in 0 4 8 20 60 91; do run "scene_$s" 14 --step=$s --autoplay; done
