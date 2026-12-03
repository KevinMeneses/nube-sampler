#!/bin/zsh
# La escucha del explorador suena igual que el archivo (archivos largos: varias vueltas del anillo). REAPER propio.
# Uso: fidelidad.sh ["Loop - Chill 90 BPM 4 compases.wav"] [segundos]
cd "$(dirname "$0")/../.."
PY=${NUBE_PY:-python3}   # necesita numpy, scipy y soundfile
python3 tools/build.py >/dev/null || exit 1
source tests/fxname.sh
DEV="$HOME/Library/Application Support/REAPER/Effects/Nube Sampler Dev"
ln -sf "$PWD/tests/explorador/grabador.jsfx" "$DEV/grabador.jsfx"
FILE="${1:-Loop - Chill 90 BPM 4 compases.wav}"; SECS="${2:-5}"
LOG="$PWD/tests/out/fidelidad.log"; RAW="$PWD/tests/out/fidelidad.raw"
printf "LOG=%s\nDIR=%s\nFILE=%s\nSECS=%s\nRAW=%s\n" "$LOG" "$PWD" "$FILE" "$SECS" "$RAW" > tests/out/explorador.txt
tests/reaper_propio.sh "$PWD/tests/explorador/fidelidad.lua" "$LOG" >/dev/null 2>&1
rm -f "$DEV/grabador.jsfx"
cat "$LOG" | grep -v done
SR=$(awk '/^grabadas/ {print $4}' "$LOG")
$PY tests/explorador/fidelidad.py "$RAW" "samples/Nube/$FILE" "${SR:-48000}"
