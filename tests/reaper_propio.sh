#!/bin/zsh
# Corre un script Lua en un REAPER PROPIO (-newinst: instancia aparte; "-new" solo abre un proyecto nuevo y, si el
# usuario tiene REAPER abierto, el script corre DENTRO de su REAPER). Cierra solo ese proceso.
# Uso: reaper_propio.sh script.lua log.txt
until mkdir /tmp/nube-reaper.lock 2>/dev/null; do sleep 5; done
trap 'rmdir /tmp/nube-reaper.lock 2>/dev/null' EXIT
rm -f "$2"
OUT=$(mktemp)
/Applications/REAPER.app/Contents/MacOS/REAPER -newinst -nosplash "$1" >"$OUT" 2>&1 & RPID=$!
sleep 3
if grep -q "activating running instance" "$OUT" || ! ps -p $RPID >/dev/null; then
  echo "ABORTADO: REAPER no abrió una instancia propia (el script pudo ir al REAPER del usuario)"; cat "$OUT"; exit 3
fi
for i in $(seq 1 1500); do grep -q done "$2" 2>/dev/null && break; ps -p $RPID >/dev/null || break; sleep 1; done
sleep 2; ps -o command= -p $RPID 2>/dev/null | grep -q "REAPER -newinst" && kill $RPID
cat "$2"
