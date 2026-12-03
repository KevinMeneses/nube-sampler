#!/bin/zsh
# Probar el explorador de ESTE checkout (p. ej. una rama en un worktree) en tu REAPER abierto, sin instalar nada:
# crea JS:Nube Sampler Dev y arranca el ayudante de este checkout sin agregarlo al arranque de REAPER.
# Cierra el ayudante cerrando REAPER (o déjalo: no estorba). Para instalarlo de verdad: ./install.sh desde el checkout principal.
cd "$(dirname "$0")/../.."
python3 tools/build.py >/dev/null || exit 1
source tests/fxname.sh
pgrep -xq REAPER || { echo "Abre REAPER primero."; exit 1; }
T=$(mktemp -t nube_ayudante).lua
printf 'NUBE_SAMPLER_PRUEBA = true\ndofile([[%s]])\n' "$PWD/Nube Sampler - ayudante.lua" > "$T"
/Applications/REAPER.app/Contents/MacOS/REAPER -nonewinst "$T" >/dev/null 2>&1 &
echo "Listo: en REAPER agrega \"JS: Nube Sampler Dev\" a una pista y toca Explorar (junto al sample)."
