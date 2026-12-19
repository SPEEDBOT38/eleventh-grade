G="/c/Users/divya/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe"
timeout 40 "$G" --path C:/Users/divya/eleventh-grade -- "$@" --quit=14 --fresh --nosave 2>&1 | grep -v "^Godot Engine\|D3D12\|V-Sync"
