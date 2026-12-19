#!/bin/bash
# Builds build/EleventhGrade/: the Godot 4.8 release runtime as EleventhGrade.exe next to the project files it runs.
# The game loads its PNGs straight from disk (no editor import), so the files ship loose instead of in a .pck.
# Usage: bash tools/build_win.sh [path to windows_release_x86_64.exe]
set -e
cd "$(dirname "$0")/.."
TPL="${1:-$APPDATA/Godot/export_templates/4.8.stable/windows_release_x86_64.exe}"
[ -f "$TPL" ] || { echo "Godot 4.8 Windows release template not found at $TPL (Editor > Manage Export Templates installs it)"; exit 1; }
OUT=build/EleventhGrade
rm -rf "$OUT"; mkdir -p "$OUT"
cp "$TPL" "$OUT/EleventhGrade.exe"
cp project.godot main.tscn "$OUT/"
# .godot holds the script class cache the runtime cannot rebuild; raw/ and _probe/ are working files
tar -cf - --exclude='raw' --exclude='_probe' --exclude='contact_*.jpg' --exclude='*.import' --exclude='shader_cache' \
	.godot scripts assets | tar -xf - -C "$OUT"
printf 'ELEVENTH GRADE\r\n\r\nDouble-click EleventhGrade.exe. Keep it in this folder: it reads the files next to it.\r\nWindows 10/11, 64-bit. Controls: A/D move, W jump, S crouch, J/K/L attack, U tag, I assist, O super, Esc pause.\r\n' > "$OUT/README.txt"
du -sh "$OUT"; find "$OUT" -type f | wc -l
