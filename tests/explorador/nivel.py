import sys, numpy as np, soundfile as sf
x, sr = sf.read(sys.argv[1]); x = x if x.ndim == 1 else x[:, 0]
for a, b in [(0.2, 0.55), (0.8, 1.15)]:
    s = x[int(a*sr):int(b*sr)]; print(f"{a}-{b}s: rms {20*np.log10(np.sqrt(np.mean(s**2))+1e-15):.1f} dB")
