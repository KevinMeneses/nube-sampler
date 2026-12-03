#!/bin/zsh
# Pruebas del explorador con el mouse de verdad, en un REAPER propio. MUEVE EL MOUSE: no correr si alguien usa la Mac.
cd "$(dirname "$0")/../.."
python3 tools/build.py >/dev/null && python3 tools/check_names.py && python3 tools/check_order.py || exit 1
source tests/fxname.sh
LOG="$PWD/tests/out/mouse.log"
printf "LOG=%s\nDIR=%s\n" "$LOG" "$PWD" > tests/out/explorador.txt
rm -f "$LOG" tests/out/mouse_state.txt tests/out/mouse_stop tests/out/mouse_*.png(N)
tests/reaper_propio.sh "$PWD/tests/explorador/mouse_host.lua" "$LOG" >/dev/null 2>&1 &
python3 tests/explorador/mouse.py
touch tests/out/mouse_stop
wait
