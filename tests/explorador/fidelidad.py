"""Compara la escucha grabada (float32 crudo, canal izquierdo) con el archivo: alinea por correlación, quita la ganancia
de la escucha (-6 dB) y mide el residuo después del fundido de entrada. Uso: fidelidad.py grabado.raw archivo.wav srate"""
import sys, numpy as np, soundfile as sf
from scipy.signal import resample_poly
rec = np.fromfile(sys.argv[1], dtype="<f4").astype(float)
x, sr = sf.read(sys.argv[2]); x = x if x.ndim == 1 else x[:, 0]
out_sr = int(float(sys.argv[3]))
if sr != out_sr: x = resample_poly(x, out_sr, sr)
nz = np.flatnonzero(np.abs(rec) > 1e-6)
if len(nz) == 0: print("MAL silencio"); sys.exit(1)
rec = rec[nz[0]:]
n = min(len(rec), len(x)); seg = 4096
# desfase fino (el primer valor no nulo cae dentro del fundido)
best = max(range(0, 600), key=lambda k: abs(np.dot(rec[k:k + seg], x[:seg])) if k + seg < len(rec) else 0)
start = max(0, nz[0] * 0)
r = rec[300:n - 300]; ref = x[300 - best:n - 300 - best] if best <= 300 else None
if ref is None or len(ref) != len(r): print("MAL alineacion", best); sys.exit(1)
g = np.dot(r, ref) / np.dot(ref, ref)
res = r - g * ref
db = lambda v: 20 * np.log10(v + 1e-15)
print(f"grabado {len(rec)/out_sr:.2f} s de {len(x)/out_sr:.2f} s, ganancia {db(abs(g)):.2f} dB (esperado -6.00), "
      f"residuo {db(np.sqrt(np.mean(res**2)) / np.sqrt(np.mean((g*ref)**2))):.1f} dB, peor muestra {db(np.max(np.abs(res))):.1f} dBFS")
