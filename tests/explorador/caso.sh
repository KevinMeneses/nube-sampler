#!/bin/zsh
# Corre un solo caso de render_cases.lua en un REAPER propio con el FX dado. Uso: caso.sh <caso> <JS:...>
cd "$(dirname "$0")/../.."
PY=${NUBE_PY:-python3}   # necesita numpy, scipy y soundfile
LIB="$HOME/Library/Application Support/REAPER/Data/Nube Sampler/zz_pruebas"
mkdir -p "$LIB" tests/out && cp -R tests/samples/. "$LIB/"
echo "$1" > tests/out/only.txt; echo "$2" > tests/out/fx.txt
tests/reaper_propio.sh "$PWD/tests/render_cases.lua" "$PWD/tests/out/log.txt" >/dev/null 2>&1
rm -rf "$LIB"
$PY tests/check.py 2>&1
