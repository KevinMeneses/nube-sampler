#!/bin/zsh
# Zonas o kit desde el explorador en un REAPER propio (zonas.sh [zonas|kit]): no toca el REAPER del usuario ni mueve
# el mouse. Las lineas "SHOT nombre" del registro sacan una captura de la ventana: tests/out/<lua>_<nombre>.png
cd "$(dirname "$0")/../.."
python3 tools/build.py >/dev/null && python3 tools/check_names.py && python3 tools/check_order.py || exit 1
source tests/fxname.sh
LUA="${1:-zonas}"
LOG="$PWD/tests/out/$LUA.log"
printf "LOG=%s\nDIR=%s\n" "$LOG" "$PWD" > "tests/out/$LUA.txt"
rm -f "$LOG" "$LOG.wait" tests/out/${LUA}_*.png(N)
tests/reaper_propio.sh "$PWD/tests/explorador/$LUA.lua" "$LOG" >/dev/null 2>&1 &
done_shots=""
for i in $(seq 1 240); do
  [ -f "$LOG" ] || { sleep 0.5; continue; }
  for s in $(grep '^SHOT ' "$LOG" | awk '{print $2}'); do
    case " $done_shots " in *" $s "*) continue;; esac
    touch "$LOG.wait"
    wid=$(swift tests/winid.swift "zz $LUA")
    [ -n "$wid" ] && screencapture -x -o -l$wid "tests/out/${LUA}_$s.png"
    done_shots="$done_shots $s"; rm -f "$LOG.wait"
  done
  grep -q '^done' "$LOG" && break
  sleep 0.5
done
wait
grep -v '^SHOT' "$LOG"
