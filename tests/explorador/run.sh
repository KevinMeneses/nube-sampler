#!/bin/zsh
# Prueba del explorador en un REAPER propio (no toca el REAPER del usuario ni mueve el mouse).
# Capturas en tests/out/explorador_*.png
cd "$(dirname "$0")/../.."
python3 tools/build.py >/dev/null && python3 tools/check_names.py && python3 tools/check_order.py || exit 1
source tests/fxname.sh
LOG="$PWD/tests/out/explorador.log"
printf "LOG=%s\nDIR=%s\n" "$LOG" "$PWD" > tests/out/explorador.txt
rm -f "$LOG" "$LOG.wait" tests/out/explorador_*.png(N)
tests/reaper_propio.sh "$PWD/tests/explorador/ui_explorador.lua" "$LOG" >/dev/null 2>&1 &
done_shots=""
for i in $(seq 1 240); do
  [ -f "$LOG" ] || { sleep 0.5; continue; }
  for s in $(grep '^SHOT ' "$LOG" | awk '{print $2}'); do
    case " $done_shots " in *" $s "*) continue;; esac
    touch "$LOG.wait"
    wid=$(swift tests/winid.swift "zz explorador")
    [ -n "$wid" ] && screencapture -x -o -l$wid "tests/out/explorador_$s.png"
    done_shots="$done_shots $s"; rm -f "$LOG.wait"
  done
  grep -q '^done' "$LOG" && break
  sleep 0.5
done
wait
grep -v '^SHOT' "$LOG"
