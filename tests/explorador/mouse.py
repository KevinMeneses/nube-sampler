"""Pruebas del explorador con el MOUSE de verdad (cliclick), en un REAPER propio. Mueve el mouse: no correr si alguien
usa la computadora. El plugin publica sus zonas de clic y lo que ve el mouse (gancho de prueba): cada clic va al centro
real del control, y antes se comprueba que el plugin ve el mouse encima de ese control.
Uso: tests/explorador/mouse.sh"""
import subprocess, time, pathlib, sys, shutil, os
ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "tests/out"; STATE = OUT / "mouse_state.txt"
DATA = pathlib.Path.home() / "Library/Application Support/REAPER/Data/Nube Sampler"
fails = 0
def check(name, ok, got=""):
    global fails
    fails += not ok; print(f"{'OK ' if ok else 'MAL'} {name:62s} {got}", flush=True)
def st():
    for _ in range(20):
        try:
            d = {}
            for l in STATE.read_text().splitlines():
                k, _, v = l.partition("="); d[k] = v
            d["H"] = [tuple(int(float(x)) for x in e.split(",")) for e in d.get("hits", "").split(";") if e]
            return d
        except Exception: time.sleep(0.05)
def g(i): return float(st()[f"g{i}"])
def wait(cond, t=2.0):
    t0 = time.time()
    while time.time() - t0 < t:
        if cond(): return True
        time.sleep(0.1)
    return cond()
def cc(*a): subprocess.run(["cliclick", "-w", "60", *a], check=True)

# ---- ventana y calibración (pantalla = origen + gfx / escala)
for _ in range(60):
    if STATE.exists(): break
    time.sleep(0.5)
time.sleep(2)
pid = subprocess.run(["pgrep", "-f", "REAPER -newinst"], capture_output=True, text=True).stdout.split()[0]
wp = subprocess.run(["swift", str(ROOT / "tests/explorador/winpos.swift"), pid, "Nube Sampler"], capture_output=True, text=True).stdout.split()
if not wp: print("MAL no encuentro la ventana del FX"); sys.exit(1)
WID, WXp, WYp, WWp, WHp = map(int, wp)
subprocess.run(["osascript", "-e", f'tell application "System Events" to set frontmost of (first process whose unix id is {pid}) to true'])
time.sleep(0.8)
def mouse_at(sx, sy):
    cc(f"m:{sx},{sy}"); time.sleep(0.35); d = st(); return float(d["g9116"]), float(d["g9117"])
ax, ay = WXp + WWp // 2, WYp + WHp // 2
gx1, gy1 = mouse_at(ax, ay); gx2, gy2 = mouse_at(ax + 120, ay + 90)
SCX, SCY = (gx2 - gx1) / 120, (gy2 - gy1) / 90
OX, OY = ax - gx1 / SCX, ay - gy1 / SCY
print(f"ventana {WWp}x{WHp} en {WXp},{WYp}; gfx {g(9125):.0f}x{g(9126):.0f}; escala {SCX:.2f}; origen {OX:.0f},{OY:.0f}")
def scr(gx, gy): return round(OX + gx / SCX), round(OY + gy / SCY)
def shot(name):
    time.sleep(0.4); subprocess.run(["screencapture", "-x", "-o", f"-l{WID}", str(OUT / f"mouse_{name}.png")])
def rect(i):
    for x, y, w, h, hid in reversed(st()["H"]):
        if hid == i: return x, y, w, h
def center(i, fx=0.5, fy=0.5):
    r = rect(i)
    if not r: return None
    return scr(r[0] + r[2] * fx, r[1] + r[3] * fy)
def over(i, fx=0.5, fy=0.5):
    """mueve el mouse al control i y comprueba que el plugin lo ve encima (si no, el clic caería en otra cosa)"""
    p = center(i, fx, fy)
    if not p: check(f"existe el control {i}", False); return None
    clic(p, 0)
    ok = wait(lambda: int(g(9121)) == i, 1.5)
    if not ok: check(f"el mouse sobre el control {i} llega a ese control", False, f"ve {int(g(9121))}")
    return p
def click(i, fx=0.5, fy=0.5):
    p = over(i, fx, fy)
    if p:
        released(); n0 = g(9128); clic(p, 1, 120); time.sleep(0.35)
        if not wait(lambda: g(9128) != n0, 1.5): print(f"   (el plugin no vio la pulsacion en {i})")
CLIC = OUT / "clic"
if not CLIC.exists(): subprocess.run(["swiftc", "-O", "-o", str(CLIC), str(ROOT / "tests/explorador/clic.swift")], check=True)
def clic(p, times=1, hold=80):
    # clics con la fuente de eventos del sistema: con los de cliclick REAPER a veces sigue viendo el boton apretado
    # segundos despues de soltarlo (mouse_cap), y el clic siguiente no cuenta (medido)
    subprocess.run([str(CLIC), str(p[0]), str(p[1]), str(times), str(hold)], check=True)
def released():
    # el soltar de un clic sintetico a veces le llega a REAPER 0.6-1.2 s tarde, aun en el fondo vacio (medido): mientras
    # el plugin vea el boton apretado, la pulsacion siguiente no es un flanco y se pierde. Esperar a que lo vea suelto
    if not wait(lambda: g(9137) == 0, 3): print("   (el boton sigue apretado para el plugin)")
def dclick(i):
    p = over(i)
    if p: released(); clic(p, 2); time.sleep(0.6); released()
# teclas por System Events: las flechas de cliclick (kp:) no le llegan a REAPER (medido)
KC = {"arrow-down": 125, "arrow-up": 126, "arrow-left": 123, "arrow-right": 124, "enter": 36, "delete": 51}
def key(k): subprocess.run(["osascript", "-e", f'tell application "System Events" to key code {KC[k]}']); time.sleep(0.4)
def type_text(t): subprocess.run(["osascript", "-e", f'tell application "System Events" to keystroke "{t}"']); time.sleep(0.5)
def favs(): f = DATA / ".explorador/favoritos.txt"; return f.read_text() if f.exists() else ""
def root_row(name):
    """fila de una carpeta de la raiz: la biblioteca es la de REAPER (Data/Nube Sampler) y puede tener mas carpetas
    que las de fabrica, asi que se busca por nombre eligiendo cada fila por el gancho de pruebas (sin mouse)"""
    for k in range(int(g(9101))):
        (OUT / "mouse_cmd.txt").write_text(f"3 {2000 + k} 0\n"); time.sleep(0.5)
        if st()["sel"] == name: return k
    check(f"la raiz tiene la carpeta {name}", False); return 0

# el primer clic tras abrir solo activa la ventana: uno en la barra superior, sin controles
p = scr(60, 22); cc(f"c:{p[0]},{p[1]}"); time.sleep(0.4)

click(858); check("clic en Explorar abre el panel", wait(lambda: g(9100) == 1), g(9100))
check("raiz: las carpetas (4 de fabrica o mas)", wait(lambda: g(9101) >= 4), g(9101)); shot("1_raiz")
NROOT = int(g(9101)); RN = root_row("Nube"); RB = root_row("Nube baja")
over(2000); check("el panel tapa la forma de onda (fila 1 = control de la fila)", int(g(9121)) == 2000, int(g(9121)))
click(2000 + RN); check("clic en una carpeta: la elige sin entrar", g(9102) == RN and g(9104) == -1, st()["sel"])
dclick(2000 + RN); check("doble clic en la carpeta: entra a Nube (14)", wait(lambda: g(9101) == 14), g(9101))
click(2001)
heard = wait(lambda: g(9105) == 1 or g(9106) > 0 or float(st()["peak"]) > -60, 1.5)   # un golpe corto se le escapa al medidor (se lee cada 0.1 s)
check("clic en un archivo: lo elige", st()["sel"] == "Nube/Bateria - Clap.wav", st()["sel"])
check("y suena (pico en la pista, dB)", heard, st()["peak"]); shot("2_escuchando")
check("forma de onda del elegido: leida entera", wait(lambda: g(9138) == 1 and g(9139) == 1, 3), f"ok {g(9138)} avance {g(9139)}")
click(2010)
check("otro archivo largo suena (Escuchar activo)", wait(lambda: g(9105) == 1), st()["sel"])
sp0 = st()["spath"]; time.sleep(0.6); click(2010); check("clic en el que suena: lo para (sin cargarlo)", wait(lambda: g(9105) == 0) and st()["spath"] == sp0, st()["spath"])
time.sleep(0.6); click(2010); wait(lambda: g(9105) == 1)
click(907); check("boton Parar detiene la escucha", wait(lambda: g(9105) == 0), g(9105))
click(907); check("boton Escuchar la vuelve a empezar", wait(lambda: g(9105) == 1), g(9105))
click(907); wait(lambda: g(9105) == 0)
dclick(2002); check("doble clic en un archivo: lo carga", wait(lambda: st()["spath"] == "Nube Sampler/Nube/Bateria - Hat abierto.wav"), st()["spath"])
check("y cierra el explorador (vuelve al sampler)", wait(lambda: g(9100) == 0), g(9100))
click(858); check("Explorar de nuevo: abre en la misma carpeta", wait(lambda: g(9100) == 1 and g(9101) == 14), g(9101))
click(2003); name = st()["sel"]
click(2103); check("clic en la estrella: queda en favoritos.txt", wait(lambda: name in favs()), name)
check("la estrella no cambia lo elegido", st()["sel"] == name, st()["sel"])
click(2199); check("boton Favoritos: vista con el marcado", wait(lambda: g(9103) == 2 and g(9101) >= 1), g(9101)); shot("3_favoritos")
click(2100); check("quitar la estrella desde Favoritos", wait(lambda: name not in favs()), "")
click(2198); check("boton Toda la biblioteca: vuelve a la raiz", wait(lambda: g(9103) == 0 and g(9104) == -1), g(9104))
click(2200 + RB); check("carpeta de la columna izquierda (Nube baja): entra", wait(lambda: g(9127) == 0 and st()["sel"].startswith("Nube baja/")), st()["sel"])
click(901); check("boton < sube a la raiz", wait(lambda: g(9104) == -1), g(9104))
# teclado real (por System Events). Esc no se prueba: REAPER se lo queda y le quita el foco a la ventana (medido)
type_text("a")
check("teclear busca en toda la biblioteca", wait(lambda: g(9103) == 1 and g(9101) > 10), g(9101)); shot("4_buscar")
top0 = g(9122); over(2002); subprocess.run(["swift", str(ROOT / "tests/scroll.swift"), "-3"]); time.sleep(0.5)
check("rueda sobre la lista: baja", g(9122) > top0, f"{top0} -> {g(9122)} de {g(9101)}")
subprocess.run(["swift", str(ROOT / "tests/scroll.swift"), "3"]); time.sleep(0.4)
type_text("b"); n_ab = g(9101); key("delete")
check("borrar (teclado real) quita la ultima letra", wait(lambda: g(9101) > n_ab and g(9103) == 1), f"{n_ab} -> {g(9101)}")
click(905); check("la x de la busqueda la limpia", wait(lambda: g(9103) == 0), g(9103))
dclick(2000 + RN); wait(lambda: g(9101) == 14)
key("arrow-down"); check("flecha abajo (teclado real): siguiente y suena", wait(lambda: g(9102) == 1 and g(9105) == 1), st()["sel"])
key("arrow-up"); check("flecha arriba (teclado real)", wait(lambda: g(9102) == 0), g(9102))
click(907); wait(lambda: g(9105) == 0)
key("arrow-right"); check("flecha derecha en un archivo (parado): lo vuelve a escuchar", wait(lambda: g(9105) == 1 and g(9102) == 0), g(9105))
click(907); wait(lambda: g(9105) == 0)
click(913); check("clic en la forma de onda: lo escucha", wait(lambda: g(9105) == 1), g(9105)); shot("2b_onda")
key("arrow-down"); time.sleep(0.6)
key("enter"); check("Enter (teclado real) carga", wait(lambda: st()["spath"].endswith("Bateria - Clap.wav")), st()["spath"])
check("y cierra el explorador", wait(lambda: g(9100) == 0), g(9100))
click(858); wait(lambda: g(9100) == 1 and g(9101) == 14)
key("arrow-left"); check("flecha izquierda (teclado real) sube", wait(lambda: g(9104) == -1), g(9104))
key("arrow-right"); check("flecha derecha (teclado real) entra", wait(lambda: g(9101) == 14), g(9101))
key("delete"); check("borrar sin busqueda (teclado real) sube", wait(lambda: g(9104) == -1), g(9104))
# volumen y opciones
r = rect(911)
if r:
    a, b = scr(r[0] + 8, r[1] + r[3] / 2), scr(r[0] + r[2] - 2, r[1] + r[3] / 2)
    over(911); cc(f"m:{a[0]},{a[1]}", f"dd:{a[0]},{a[1]}", "w:150")
    for k in range(1, 9): cc(f"m:{a[0] + (b[0] - a[0]) * k // 8},{a[1]}")
    cc(f"du:{b[0]},{b[1]}"); time.sleep(0.4)
    check("arrastrar el volumen al final: +6 dB", g(9123) >= 5.5, g(9123))
    dclick(911); check("doble clic en el volumen: -6 dB", wait(lambda: g(9123) == -6), g(9123))
    over(911); subprocess.run(["swift", str(ROOT / "tests/scroll.swift"), "1"]); time.sleep(0.4)
    check("rueda sobre el volumen: sube", g(9123) > -6, g(9123))
click(910); check("Escuchar al elegir: se apaga", wait(lambda: g(9124) == 0), g(9124))
dclick(2000 + RN); wait(lambda: g(9101) == 14); click(2001); time.sleep(0.6)
check("apagado: elegir no suena", g(9105) == 0, g(9105))
click(910); check("Escuchar al elegir: se prende", wait(lambda: g(9124) == 1), g(9124))
click(909); check("boton + Zona agrega una zona", wait(lambda: g(9108) >= 1), g(9108))
sp = st()["spath"]; r = rect(998)
if r:
    p = scr(r[0] + r[2] / 2, r[1] + r[3] - 30); cc(f"c:{p[0]},{p[1]}"); time.sleep(0.5)
    check("clic en el fondo vacio de la lista no hace nada", st()["spath"] == sp and g(9100) == 1, int(g(9121)))
click(903); check("Actualizar no rompe nada", wait(lambda: g(9101) == 14 and g(9100) == 1), g(9101))
# arrastrar una carpeta del Finder (el arrastre sintético de macOS no siempre suelta)
if os.environ.get("NUBE_DROP", "1") == "1":
    dd = OUT / "zz arrastre prueba"; dd.mkdir(parents=True, exist_ok=True)
    shutil.copy(ROOT / "samples/Nube/Bateria - Clap.wav", dd / "clap.wav")
    click(901); wait(lambda: g(9104) == -1)
    src = subprocess.Popen(["swift", str(ROOT / "tests/dragsrc.swift"), str(dd), "60", "500"], stdout=subprocess.PIPE, text=True)
    src.stdout.readline(); time.sleep(0.8)
    t = center(998)
    cc("m:100,540", "dd:100,540")
    for k in range(1, 13): cc(f"m:{100 + (t[0] - 100) * k // 12},{540 + (t[1] - 540) * k // 12}")
    time.sleep(0.4); cc(f"du:{t[0]},{t[1]}"); time.sleep(0.3); src.kill()
    ok = wait(lambda: g(9101) == NROOT + 1, 4)
    check("arrastrar una carpeta la agrega a la biblioteca (una carpeta mas)", ok, g(9101)); shot("5_carpeta_agregada")
    link = DATA / "zz arrastre prueba"
    if link.is_symlink(): link.unlink()
    shutil.rmtree(dd, ignore_errors=True)
    click(903); wait(lambda: g(9101) == NROOT)
p = scr(60, 22); cc(f"c:{p[0]},{p[1]}"); time.sleep(0.4)       # tras el arrastre, devolver el foco a la ventana
click(904); check("boton Cerrar", wait(lambda: g(9100) == 0), g(9100)); shot("6_cerrado")
print("FALLAS:", fails)
