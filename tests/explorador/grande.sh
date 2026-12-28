#!/bin/zsh
# Biblioteca grande (más de 10 000 archivos) en un REAPER propio con su PROPIA carpeta de recursos (-cfgfile): no toca
# la biblioteca ni el índice del usuario. Uso: grande.sh <carpeta con miles de audios>
cd "$(dirname "$0")/../.."
[ -d "$1" ] || { echo "Uso: $0 <carpeta con miles de audios>"; exit 1; }
python3 tools/build.py >/dev/null && python3 tools/check_names.py && python3 tools/check_order.py || exit 1
RES=$(mktemp -d -t nube_reaper); LOG="$PWD/tests/out/grande.log"; mkdir -p tests/out; rm -f "$LOG"
USR="$HOME/Library/Application Support/REAPER"
mkdir -p "$RES/Effects/Nube Sampler Dev" "$RES/Data/Nube Sampler"
cp "$USR/reaper.ini" "$RES/reaper.ini"
ln -s "$PWD/nube_sampler.jsfx" "$RES/Effects/Nube Sampler Dev/nube_sampler.jsfx"
for d in "$USR/Data/Nube Sampler"/*(N/) "$USR/Data/Nube Sampler"/*(N@); do ln -sfn "${d:A}" "$RES/Data/Nube Sampler/${d:t}"; done
ln -sfn "${1:A}" "$RES/Data/Nube Sampler/zz Biblioteca grande"
printf "LOG=%s\nDIR=%s\n" "$LOG" "$PWD" > tests/out/explorador.txt
echo "JS:Nube Sampler Dev/nube_sampler.jsfx" > tests/out/fx.txt
until mkdir /tmp/nube-reaper.lock 2>/dev/null; do sleep 1; done
/Applications/REAPER.app/Contents/MacOS/REAPER -newinst -nosplash -cfgfile "$RES/reaper.ini" "$PWD/tests/explorador/${2:-grande.lua}" >/dev/null 2>&1 & P=$!
for i in $(seq 1 90); do grep -qs '^done' "$LOG" && break; ps -p $P >/dev/null || break; sleep 0.5; done
kill $P 2>/dev/null; rmdir /tmp/nube-reaper.lock; rm -rf "$RES"   # RES solo tiene enlaces y archivos de esta prueba
cat "$LOG"
